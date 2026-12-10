import Flutter
import Foundation
import NearbyConnections

final class ChatCercanoBridge: NSObject, FlutterStreamHandler {
  private let metodos: FlutterMethodChannel
  private let eventos: FlutterEventChannel
  private var sink: FlutterEventSink?
  private var activa: SesionCercana?

  init(messenger: FlutterBinaryMessenger) {
    metodos = FlutterMethodChannel(name: "agrovida/chat_cercano", binaryMessenger: messenger)
    eventos = FlutterEventChannel(name: "agrovida/chat_cercano/eventos", binaryMessenger: messenger)
    super.init()
    metodos.setMethodCallHandler { [weak self] llamada, resultado in
      self?.manejar(llamada, resultado)
    }
    eventos.setStreamHandler(self)
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError? {
    sink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    detener()
    return nil
  }

  private func manejar(_ llamada: FlutterMethodCall, _ resultado: @escaping FlutterResult) {
    let argumentos = llamada.arguments as? [String: Any]
    guard let id = argumentos?["sesion"] as? String else {
      resultado(error("argumentos", "Faltan datos de la conversación."))
      return
    }
    switch llamada.method {
    case "iniciar":
      let etiquetas = argumentos?["integrantes"] as? [String]
      let recibir = argumentos?["recibir"] as? Bool
      guard activa == nil,
        let etiqueta = argumentos?["etiqueta"] as? String,
        recibir != nil || etiquetas?.isEmpty == false else {
        resultado(error("nearby", "No se pudo iniciar la conexión cercana."))
        return
      }
      let sesion = SesionCercana(
        id: id, etiqueta: Data(etiqueta.utf8),
        integrantes: etiquetas.map { Set($0.map { Data($0.utf8) }) }
      ) { [weak self] evento in
        guard self?.activa?.id == id else { return }
        self?.sink?(evento)
      }
      activa = sesion
      sesion.iniciar(recibir: recibir == true) { fallo in
        DispatchQueue.main.async {
          resultado(fallo == nil ? nil : self.error(
            "nearby", "No se pudo iniciar. Revisa Bluetooth y el permiso de red local."))
        }
      }
    case "verificar":
      guard let sesion = activa, sesion.id == id,
        let aceptar = argumentos?["aceptar"] as? Bool,
        sesion.verificar(aceptar, endpoint: argumentos?["endpoint"] as? String) else {
        resultado(error("verificacion", "No hay una conexión por verificar."))
        return
      }
      resultado(nil)
    case "enviar":
      guard let sesion = activa, sesion.id == id,
        let datos = argumentos?["datos"] as? FlutterStandardTypedData,
        sesion.enviar(datos.data, endpoint: argumentos?["endpoint"] as? String, completion: { fallo in
          DispatchQueue.main.async {
            resultado(fallo == nil ? nil : self.error("datos", "No se pudo enviar el mensaje."))
          }
        }) else {
        resultado(error("datos", "El otro teléfono no está conectado."))
        return
      }
    case "cerrarEnlace":
      if activa?.id == id, let endpoint = argumentos?["endpoint"] as? String {
        activa?.cerrarEnlace(endpoint)
      }
      resultado(nil)
    case "detener":
      if activa?.id == id { detener() }
      resultado(nil)
    default:
      resultado(FlutterMethodNotImplemented)
    }
  }

  private func detener() {
    let sesion = activa
    activa = nil
    sesion?.detener()
  }

  private func error(_ codigo: String, _ texto: String) -> FlutterError {
    FlutterError(code: codigo, message: texto, details: nil)
  }
}

private final class SesionCercana: AdvertiserDelegate, DiscovererDelegate, ConnectionManagerDelegate {
  let id: String
  private let etiqueta: Data
  private let integrantes: Set<Data>?
  private let emitir: ([String: Any]) -> Void
  private let gestor: ConnectionManager
  private lazy var anunciante = Advertiser(connectionManager: gestor)
  private lazy var buscador = Discoverer(connectionManager: gestor)
  private let medios: Set<Medium> = [.bluetooth, .ble, .wifiLAN, .awdl]
  private var enlaces: [EndpointID: Enlace] = [:]
  private var detenida = false

  private var esGrupo: Bool { integrantes != nil }

  init(
    id: String, etiqueta: Data, integrantes: Set<Data>?,
    emitir: @escaping ([String: Any]) -> Void
  ) {
    self.id = id
    self.etiqueta = etiqueta
    self.integrantes = integrantes
    self.emitir = emitir
    gestor = ConnectionManager(
      serviceID: "com.agrovida.chat.cercano.v1", strategy: integrantes == nil ? .pointToPoint : .cluster)
    gestor.enableBLEV2()
    gestor.delegate = self
  }

  func iniciar(recibir: Bool, completion: @escaping (Error?) -> Void) {
    if recibir || esGrupo {
      anunciante.delegate = self
      anunciante.startAdvertising(using: etiqueta, mediums: medios) { [weak self] fallo in
        guard let self, !self.detenida, self.esGrupo, fallo == nil else {
          completion(fallo)
          return
        }
        self.buscar(completion: completion)
      }
    } else {
      buscar(completion: completion)
    }
  }

  private func buscar(completion: @escaping (Error?) -> Void) {
    buscador.delegate = self
    buscador.startDiscovery(mediums: medios, completionHandler: completion)
  }

  private func resolverEndpoint(_ endpoint: EndpointID?) -> EndpointID? {
    endpoint ?? (esGrupo ? nil : enlaces.keys.first)
  }

  func verificar(_ aceptar: Bool, endpoint: EndpointID?) -> Bool {
    guard let id = resolverEndpoint(endpoint), let enlace = enlaces[id],
      let responder = enlace.verificarConexion else { return false }
    enlace.verificarConexion = nil
    enlace.verificada = aceptar
    responder(aceptar)
    return true
  }

  func enviar(
    _ datos: Data, endpoint: EndpointID?, completion: @escaping (Error?) -> Void
  ) -> Bool {
    guard let id = resolverEndpoint(endpoint), enlaces[id]?.conectada == true,
      datos.count <= 16_384 else { return false }
    _ = gestor.send(datos, to: [id], completionHandler: completion)
    return true
  }

  func cerrarEnlace(_ endpoint: EndpointID) {
    guard let enlace = enlaces.removeValue(forKey: endpoint) else { return }
    enlace.verificarConexion?(false)
    gestor.disconnect(from: endpoint)
  }

  func detener() {
    detenida = true
    anunciante.delegate = nil
    buscador.delegate = nil
    gestor.delegate = nil
    for endpoint in Array(enlaces.keys) { cerrarEnlace(endpoint) }
    anunciante.stopAdvertising()
    buscador.stopDiscovery()
  }

  private func reservar(_ endpoint: EndpointID, etiqueta remota: Data) -> Enlace? {
    if let existente = enlaces[endpoint] {
      return existente.etiqueta == remota ? existente : nil
    }
    if let integrantes {
      guard integrantes.contains(remota),
        !enlaces.values.contains(where: { $0.etiqueta == remota }) else { return nil }
    } else if remota != etiqueta || !enlaces.isEmpty {
      return nil
    }
    let enlace = Enlace(etiqueta: remota)
    enlaces[endpoint] = enlace
    return enlace
  }

  func advertiser(
    _ advertiser: Advertiser, didReceiveConnectionRequestFrom endpointID: EndpointID,
    with context: Data, connectionRequestHandler: @escaping (Bool) -> Void
  ) {
    guard !detenida, reservar(endpointID, etiqueta: context) != nil else {
      connectionRequestHandler(false)
      return
    }
    connectionRequestHandler(true)
  }

  func discoverer(_ discoverer: Discoverer, didFind endpointID: EndpointID, with context: Data) {
    guard !detenida, enlaces[endpointID] == nil,
      !esGrupo || etiqueta.lexicographicallyPrecedes(context),
      reservar(endpointID, etiqueta: context) != nil else { return }
    discoverer.requestConnection(to: endpointID, using: etiqueta, mediums: medios) { [weak self] fallo in
      if fallo != nil {
        DispatchQueue.main.async {
          self?.enlaces.removeValue(forKey: endpointID)
          self?.evento("error", [
            "endpoint": endpointID, "mensaje": "No se pudo conectar con el otro teléfono.",
          ])
        }
      }
    }
  }

  func discoverer(_ discoverer: Discoverer, didLose endpointID: EndpointID) {}

  func connectionManager(
    _ connectionManager: ConnectionManager, didReceive verificationCode: String,
    from endpointID: EndpointID, verificationHandler: @escaping (Bool) -> Void
  ) {
    guard let enlace = enlaces[endpointID], enlace.verificarConexion == nil else {
      verificationHandler(false)
      return
    }
    enlace.verificarConexion = verificationHandler
    evento("verificar", [
      "endpoint": endpointID, "etiqueta": String(decoding: enlace.etiqueta, as: UTF8.self),
      "codigo": verificationCode,
    ])
  }

  func connectionManager(
    _ connectionManager: ConnectionManager, didChangeTo state: ConnectionState, for endpointID: EndpointID
  ) {
    guard let enlace = enlaces[endpointID] else { return }
    switch state {
    case .connecting: break
    case .connected:
      guard enlace.verificada else {
        cerrarEnlace(endpointID)
        evento("desconectado", ["endpoint": endpointID])
        return
      }
      enlace.conectada = true
      if !esGrupo {
        anunciante.stopAdvertising()
        buscador.stopDiscovery()
      }
      evento("conectado", ["endpoint": endpointID])
    case .disconnected, .rejected:
      enlaces.removeValue(forKey: endpointID)
      evento("desconectado", ["endpoint": endpointID])
    @unknown default: break
    }
  }

  func connectionManager(
    _ connectionManager: ConnectionManager, didReceive data: Data, withID payloadID: PayloadID,
    from endpointID: EndpointID
  ) {
    guard enlaces[endpointID]?.conectada == true, data.count <= 16_384 else { return }
    evento("datos", ["endpoint": endpointID, "datos": FlutterStandardTypedData(bytes: data)])
  }

  func connectionManager(
    _ connectionManager: ConnectionManager, didReceive stream: InputStream, withID payloadID: PayloadID,
    from endpointID: EndpointID, cancellationToken token: CancellationToken
  ) {
    token.cancel()
  }

  func connectionManager(
    _ connectionManager: ConnectionManager, didStartReceivingResourceWithID payloadID: PayloadID,
    from endpointID: EndpointID, at localURL: URL, withName name: String,
    cancellationToken token: CancellationToken
  ) {
    token.cancel()
  }

  func connectionManager(
    _ connectionManager: ConnectionManager, didReceiveTransferUpdate update: TransferUpdate,
    from endpointID: EndpointID, forPayload payloadID: PayloadID
  ) {}

  private func evento(_ tipo: String, _ campos: [String: Any] = [:]) {
    var valores = campos
    valores["tipo"] = tipo
    valores["sesion"] = id
    emitir(valores)
  }

  private final class Enlace {
    let etiqueta: Data
    var verificarConexion: ((Bool) -> Void)?
    var verificada = false
    var conectada = false

    init(etiqueta: Data) {
      self.etiqueta = etiqueta
    }
  }
}
