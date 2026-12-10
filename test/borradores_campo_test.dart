import 'dart:io';

import 'package:agrovida_movil/models/borradores_campo.dart';
import 'package:agrovida_movil/models/terreno.dart';
import 'package:agrovida_movil/models/trabajador_asignable.dart';
import 'package:agrovida_movil/state/borradores_campo.dart';
import 'package:agrovida_movil/state/envio_borradores_campo.dart';
import 'package:agrovida_movil/state/terreno_creation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'envía ambos borradores programados al reconectar una sola vez',
    () async {
      final raiz = await Directory.systemTemp.createTemp('agrovida-cola');
      addTearDown(() => raiz.delete(recursive: true));
      final borradores = BorradoresCampo(
        usuarioId: 'admin',
        trabajadorId: 'trabajador',
        directorio: () async => raiz,
      );
      addTearDown(borradores.dispose);
      final fecha = DateTime(2026, 12, 9);
      await borradores.guardarTerreno(
        id: 'terreno',
        terreno: Terreno(
          nombre: 'Lote nuevo',
          propietario: 'Ana',
          fincaNombre: 'Finca Ana',
          latitud: 15,
          longitud: -91,
          creadoEn: fecha,
          limite: const [
            PuntoBorde(latitud: 15, longitud: -91),
            PuntoBorde(latitud: 15, longitud: -91.01),
            PuntoBorde(latitud: 15.01, longitud: -91),
          ],
        ),
        asignados: const [
          TrabajadorAsignable(
            publicId: 'carlos',
            nombre: 'Carlos',
            correo: '',
            rol: 'Trabajador',
          ),
        ],
      );
      await borradores.guardarActividad(
        DatosBorradorActividad(
          parcelaId: 'parcela',
          responsableId: 'carlos',
          cicloId: 'ciclo',
          fecha: fecha,
          tipo: 'INSPECCION',
          titulo: 'Revisar el lote',
        ),
        id: 'actividad',
      );
      await borradores.guardarActividad(
        const DatosBorradorActividad(titulo: 'En preparación'),
        id: 'incompleto',
      );
      await expectLater(borradores.programar('incompleto'), throwsStateError);
      await borradores.programar('terreno');
      await borradores.programar('actividad');

      var servidorDisponible = false;
      final enviados = <String>[];
      final sincronizacion = EnvioBorradoresCampo(
        borradores: borradores,
        hayServidor: () async => servidorDisponible,
        registrarTerreno: (borrador) async {
          expect(borrador.asignados.single.publicId, 'carlos');
          enviados.add(borrador.id);
          return null;
        },
        registrarActividad: (borrador) async {
          expect(borrador.datos.paraRegistrar().cicloPublicId, 'ciclo');
          enviados.add(borrador.id);
          return null;
        },
      );
      addTearDown(sincronizacion.dispose);
      sincronizacion.activar(true);
      await sincronizacion.sincronizar();
      expect(enviados, isEmpty);
      expect(borradores.pendientes, ['terreno', 'actividad']);
      await expectLater(
        borradores.eliminarTerreno('terreno'),
        throwsStateError,
      );

      servidorDisponible = true;
      await Future.wait([
        sincronizacion.sincronizar(),
        sincronizacion.sincronizar(),
      ]);
      await sincronizacion.sincronizar();
      expect(enviados, ['terreno', 'actividad']);
      expect(borradores.pendientes, isEmpty);
      expect(borradores.terrenos, isEmpty);
      expect(borradores.actividades.single.id, 'incompleto');
    },
  );

  test('un envío interrumpido requiere confirmación al abrir la app', () async {
    final raiz = await Directory.systemTemp.createTemp('agrovida-interrumpido');
    addTearDown(() => raiz.delete(recursive: true));
    BorradoresCampo abrir() {
      final borradores = BorradoresCampo(
        usuarioId: 'admin',
        trabajadorId: 'trabajador',
        directorio: () async => raiz,
      );
      addTearDown(borradores.dispose);
      return borradores;
    }

    final inicial = abrir();
    await inicial.guardarActividad(
      DatosBorradorActividad(
        parcelaId: 'parcela',
        responsableId: 'carlos',
        tipo: 'RIEGO',
        titulo: 'Revisar riego',
        fecha: DateTime(2026, 12, 9),
      ),
      id: 'actividad',
    );
    await inicial.programar('actividad');
    expect((await inicial.prepararEnvio('actividad'))?.actividad, isNotNull);
    expect(await inicial.prepararEnvio('actividad'), isNull);

    final restaurado = abrir();
    await restaurado.listo;
    expect(restaurado.pendientes, isEmpty);
    expect(
      restaurado.envio('actividad')?.estado,
      EstadoEnvioBorrador.porConfirmar,
    );
    await expectLater(restaurado.programar('actividad'), throwsStateError);
    await restaurado.volverABorrador('actividad');
    expect(restaurado.editable('actividad'), isTrue);
  });

  test(
    'restaura una sola edición por parcela y conserva la versión original',
    () async {
      final raiz = await Directory.systemTemp.createTemp('agrovida-edicion');
      addTearDown(() => raiz.delete(recursive: true));
      BorradoresCampo abrir() {
        final borradores = BorradoresCampo(
          usuarioId: 'admin',
          trabajadorId: 'trabajador',
          directorio: () async => raiz,
        );
        addTearDown(borradores.dispose);
        return borradores;
      }

      final original = Terreno(
        id: 7,
        parcelaPublicId: 'parcela-1',
        nombre: 'Lote norte',
        descripcion: 'Información anterior',
        propietario: 'Ana',
        latitud: 15,
        longitud: -91,
        creadoEn: DateTime(2026, 12, 8),
      );
      final primero = abrir();
      await primero.guardarTerreno(
        terreno: original.copyWith(parcelaPublicId: '', nombre: 'Lote nuevo'),
        asignados: const [],
      );
      await primero.guardarEdicionTerreno(
        original: original,
        cambios: original.copyWith(nombre: 'Primera edición'),
      );
      final id = primero.edicionTerreno('parcela-1')!.id;
      await primero.guardarEdicionTerreno(
        original: original.copyWith(descripcion: 'Renovación en el servidor'),
        cambios: original.copyWith(
          nombre: 'Lote revisado',
          propietario: 'Otro nombre',
        ),
      );

      final restaurado = abrir();
      await restaurado.listo;
      final edicion = restaurado.edicionTerreno('PARCELA-1')!;
      expect(restaurado.terrenos, hasLength(2));
      expect(edicion.id, id);
      expect(edicion.original?.descripcion, original.descripcion);
      expect(edicion.terreno.nombre, 'Lote revisado');
      expect(edicion.terreno.propietario, original.propietario);
      expect(
        restaurado.terrenos
            .singleWhere((borrador) => !borrador.esEdicion)
            .terreno
            .nombre,
        'Lote nuevo',
      );

      final actual = original.copyWith(
        nombre: 'Lote renombrado en web',
        descripcion: 'Descripción de web',
        propietario: 'Propietaria actual',
      );
      final resultado = prepararEdicionTerreno(
        edicion.original!,
        edicion.terreno,
        actual,
      );
      expect(resultado.conflictos, ['Nombre']);
      expect(resultado.terreno.nombre, 'Lote revisado');
      expect(resultado.terreno.descripcion, actual.descripcion);
      expect(resultado.terreno.propietario, actual.propietario);
      expect(
        prepararEdicionTerreno(
          edicion.original!,
          edicion.terreno,
          resultado.terreno,
        ).conflictos,
        isEmpty,
      );
    },
  );

  test(
    'persiste ambos borradores por cuenta y conserva el contorno al editar',
    () async {
      final raiz = await Directory.systemTemp.createTemp('agrovida-borradores');
      addTearDown(() => raiz.delete(recursive: true));
      BorradoresCampo abrir(String trabajador) {
        final repositorio = BorradoresCampo(
          usuarioId: 'login-$trabajador',
          trabajadorId: trabajador,
          directorio: () async => raiz,
        );
        addTearDown(repositorio.dispose);
        return repositorio;
      }

      final primero = abrir('admin');
      final fecha = DateTime(2026, 12, 8);
      final terreno = Terreno(
        nombre: 'Sector norte',
        propietario: '',
        latitud: 15,
        longitud: -91,
        creadoEn: fecha,
        limite: const [
          PuntoBorde(latitud: 15, longitud: -91),
          PuntoBorde(latitud: 15, longitud: -91.01),
          PuntoBorde(latitud: 15.01, longitud: -91),
        ],
      );
      const responsable = TrabajadorAsignable(
        publicId: 'carlos',
        nombre: 'Carlos',
        correo: '',
        rol: 'Trabajador',
      );

      await Future.wait([
        primero.guardarTerreno(
          terreno: terreno,
          asignados: const [responsable],
        ),
        primero.guardarActividad(
          DatosBorradorActividad(
            titulo: 'Revisar sector',
            cicloId: 'ciclo-uuid',
            fecha: fecha,
          ),
        ),
      ]);
      final otro = abrir('supervisor');
      final restaurado = abrir('admin');
      await Future.wait([otro.listo, restaurado.listo]);
      expect(otro.actividades, isEmpty);
      expect(otro.terrenos, isEmpty);

      final parcela = restaurado.terrenos.single;
      final actividad = restaurado.actividades.single;
      expect(
        parcela.terreno.limite.map((punto) => punto.toMap()),
        terreno.limite.map((punto) => punto.toMap()),
      );
      expect(parcela.asignados.single.publicId, 'carlos');
      expect(actividad.datos.titulo, 'Revisar sector');
      expect(actividad.datos.cicloId, 'ciclo-uuid');
      expect(actividad.datos.fecha, fecha);
      await Future.wait([
        restaurado.guardarTerreno(
          id: parcela.id,
          terreno: parcela.terreno.copyWith(propietario: 'Ana'),
          asignados: parcela.asignados,
        ),
        restaurado.eliminarActividad(actividad.id),
      ]);
      final actualizado = abrir('admin');
      await actualizado.listo;
      expect(actualizado.actividades, isEmpty);
      expect(actualizado.terrenos.single.id, parcela.id);
      expect(actualizado.terrenos.single.terreno.propietario, 'Ana');
      expect(actualizado.terrenos.single.terreno.limite, hasLength(3));
    },
  );
}
