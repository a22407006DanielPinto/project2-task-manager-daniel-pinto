import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager/models/task.dart';
import 'package:task_manager/models/weather.dart';
import 'package:task_manager/utils/formatters.dart';

void main() {
  group('Formatação de datas', () {
    test('formatDate devolve DD/MM/AAAA', () {
      expect(formatDate(DateTime(2026, 3, 5)), '05/03/2026');
    });

    test('formatRelativeDate devolve Hoje, Amanhã e Ontem', () {
      final now = DateTime.now();
      final tomorrow = DateTime(now.year, now.month, now.day + 1);
      final yesterday = DateTime(now.year, now.month, now.day - 1);

      expect(formatRelativeDate(now), 'Hoje');
      expect(formatRelativeDate(tomorrow), 'Amanhã');
      expect(formatRelativeDate(yesterday), 'Ontem');
    });
  });

  group('Modelo Task', () {
    Task buildTask({required DateTime dueDate, bool isCompleted = false}) {
      return Task(
        title: 'Teste',
        description: 'Descrição',
        category: TaskCategory.school,
        priority: TaskPriority.high,
        dueDate: dueDate,
        isCompleted: isCompleted,
      );
    }

    test('tarefa pendente com data passada está atrasada', () {
      final now = DateTime.now();
      final task = buildTask(
        dueDate: DateTime(now.year, now.month, now.day - 1),
      );
      expect(task.isOverdue, isTrue);
    });

    test('tarefa concluída nunca está atrasada', () {
      final now = DateTime.now();
      final task = buildTask(
        dueDate: DateTime(now.year, now.month, now.day - 1),
        isCompleted: true,
      );
      expect(task.isOverdue, isFalse);
    });

    test('toFirestore guarda os enums como texto', () {
      final data = buildTask(dueDate: DateTime.now()).toFirestore();
      expect(data['category'], 'school');
      expect(data['priority'], 'high');
      expect(data['isCompleted'], isFalse);
    });
  });

  group('Modelo Weather', () {
    test('converte códigos da API em condições', () {
      expect(WeatherCondition.fromCode(0), WeatherCondition.clear);
      expect(WeatherCondition.fromCode(2), WeatherCondition.cloudy);
      expect(WeatherCondition.fromCode(63), WeatherCondition.rain);
      expect(WeatherCondition.fromCode(999), WeatherCondition.unknown);
    });

    test('fromJson aceita números inteiros e decimais', () {
      final weather = Weather.fromJson({
        'temperature': 19,
        'windspeed': 21.3,
        'weathercode': 81,
      });
      expect(weather.temperature, 19.0);
      expect(weather.windSpeed, 21.3);
      expect(weather.condition, WeatherCondition.showers);
    });
  });
}
