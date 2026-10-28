class ProjectValidation {
  ProjectValidation._();

  static const int descriptionMinLength = 3;
  static const int descriptionMaxLength = 160;
  static const int detailsMinLength = 3;
  static const int detailsMaxLength = 4000;
  static const int taskTitleMinLength = 3;
  static const int taskTitleMaxLength = 160;
  static const int taskDescriptionMinLength = 3;
  static const int taskDescriptionMaxLength = 1000;

  static String? description(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Informe a descrição do projeto.';
    if (text.length < descriptionMinLength) {
      return 'Use pelo menos $descriptionMinLength caracteres.';
    }
    if (text.length > descriptionMaxLength) {
      return 'Use no máximo $descriptionMaxLength caracteres.';
    }
    if (text.contains(RegExp(r'[\n\r\t]'))) {
      return 'A descrição deve permanecer em uma única linha.';
    }
    return null;
  }

  static String? details(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Informe o detalhamento do projeto.';
    if (text.length < detailsMinLength) {
      return 'Use pelo menos $detailsMinLength caracteres.';
    }
    if (text.length > detailsMaxLength) {
      return 'Use no máximo $detailsMaxLength caracteres.';
    }
    return null;
  }

  static String? area(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Selecione a área do projeto.';
    }
    return null;
  }

  static String? period(DateTime? start, DateTime? end) {
    if (start == null) return 'Informe a data de início.';
    if (end == null) return 'Informe a data de fim.';
    if (end.isBefore(start)) {
      return 'A data de fim deve ser igual ou posterior à data de início.';
    }
    return null;
  }

  static String? taskTitle(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Informe o título da tarefa.';
    if (text.length < taskTitleMinLength) {
      return 'Use pelo menos $taskTitleMinLength caracteres.';
    }
    if (text.length > taskTitleMaxLength) {
      return 'Use no máximo $taskTitleMaxLength caracteres.';
    }
    if (text.contains(RegExp(r'[\n\r\t]'))) {
      return 'O título deve permanecer em uma única linha.';
    }
    return null;
  }

  static String? taskDescription(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    if (text.length < taskDescriptionMinLength) {
      return 'Use pelo menos $taskDescriptionMinLength caracteres ou deixe em branco.';
    }
    if (text.length > taskDescriptionMaxLength) {
      return 'Use no máximo $taskDescriptionMaxLength caracteres.';
    }
    return null;
  }
}
