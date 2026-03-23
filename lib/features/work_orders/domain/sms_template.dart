class SmsTemplate {
  final int id;
  final String titulo;
  final String mensagem;

  SmsTemplate.fromJson(Map<String, dynamic> json)
      : id = (json['id'] as num).toInt(),
        titulo = json['titulo'],
        mensagem = json['mensagem'];
}

class BatchTemplate {
  final int id;
  final String nome;
  final List<int> templateIds;
  final int delayEntreSmS;

  BatchTemplate.fromJson(Map<String, dynamic> json)
      : id = (json['id'] as num).toInt(),
        nome = json['nome'],
        templateIds = List<int>.from(json['template_ids'] ?? []),
        delayEntreSmS = json['delay_entre_sms'] ?? 0;
}
