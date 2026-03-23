# Design: Tela de Devices com Cadastro e Envio de SMS

**Data:** 2026-03-23
**Feature:** Gestão de devices disponíveis com cadastro de novo device e envio de SMS de configuração
**Status:** Aprovado

---

## Visão Geral

Adicionar acesso à listagem de devices disponíveis, cadastro de novo device e envio de SMS de configuração (template simples ou batch) a partir de dois pontos de entrada: `WorkOrderListScreen` e `WorkOrderExecutionScreen`.

---

## Arquitetura

### Novos arquivos

```
lib/features/work_orders/
├── domain/
│   └── sms_template.dart               # Modelos SmsTemplate e BatchTemplate
│   # device.dart já existe — não criar novo arquivo
├── presentation/
│   ├── devices_screen.dart             # Tela principal de devices
│   └── widgets/
│       ├── device_register_sheet.dart  # Sheet para cadastrar novo device
│       └── sms_send_sheet.dart         # Sheet para enviar template ou batch SMS
```

### Novos métodos no `WorkOrderRepository`

Todos os novos métodos usam `_dio` (porta 3666, `dioProvider`).
`getAvailableDevices()` já existe e continua usando `_fleetDio` (porta 4000) — não alterar.

| Método | Dio | Endpoint | Body / Params |
|--------|-----|----------|---------------|
| `getSmsTemplates()` | `_dio` | GET `/gestao/telecom/templates` | — |
| `getBatchTemplates()` | `_dio` | GET `/gestao/telecom/batch-templates` | — |
| `sendSms(int deviceId, int templateId)` | `_dio` | POST `/gestao/telecom/sms/send` | `{ "deviceId": deviceId, "templateId": templateId }` |
| `sendBatchSms(int deviceId, int batchTemplateId)` | `_dio` | POST `/gestao/telecom/sms/send-batch` | `{ "deviceId": deviceId, "batchTemplateId": batchTemplateId }` |
| `registerDevice(String imei, String name)` | `_dio` | POST `/traccar-api/link-device` | `{ "uniqueId": imei, "name": name }` |

> `registerDevice` é um novo método distinto de `linkDevice` (que vincula device a um usuário/cliente).
> Endpoint: `/traccar-api/link-device`. O controller `verifyAndLinkDevice` aceita `uniqueId` e `name`; cria o device no Traccar se o IMEI não existir. O campo `userId` é omitido — o device é registrado no estoque (sem vínculo com cliente), conforme regra de negócio: devices sem `PLACA` no Traccar ficam no estoque e não aparecem no mapa.

---

## Gerenciamento de estado

`DevicesScreen` usa um `FutureProvider` para a lista de devices:

```dart
final availableDevicesProvider = FutureProvider.autoDispose<List<Device>>((ref) async {
  final repo = ref.watch(workOrderRepositoryProvider);
  return repo.getAvailableDevices();
});
```

Após cadastro bem-sucedido no `DeviceRegisterSheet`, a tela chama:

```dart
ref.invalidate(availableDevicesProvider);
```

para forçar o recarregamento da lista. O sheet recebe `WidgetRef ref` via callback ou é um `ConsumerStatefulWidget` com acesso ao `ref` do contexto pai.

---

## Componentes

### `DevicesScreen` — `ConsumerStatefulWidget`

Tela completa acessada via `Navigator.push(MaterialPageRoute(...))`.

- **AppBar:** título "Devices" + ícone de busca (filtra por nome ou IMEI localmente)
- **Body:** `AsyncValue` de `availableDevicesProvider`:
  - loading → `CircularProgressIndicator`
  - error → mensagem inline + botão "Tentar novamente" (`ref.invalidate(availableDevicesProvider)`)
  - data → `ListView` de cards
- **Card de device:** nome, IMEI (`uniqueId`), status (online/offline se disponível), chip vinculado
- **Toque no card:** abre `SmsSendSheet` passando o `Device`
- **FAB (`Icons.add`):** abre `DeviceRegisterSheet`
- **Pull-to-refresh:** `RefreshIndicator` + `ref.invalidate(availableDevicesProvider)`

### `DeviceRegisterSheet` — `ConsumerStatefulWidget`

Modal bottom sheet para registrar novo device.

- Campo **IMEI** (obrigatório, `TextInputType.number`, validator: 15 dígitos numéricos)
- Campo **Nome** (obrigatório)
- Botão confirmar com `_isLoading` guard → chama `registerDevice(imei, name)`
- Sucesso: `Navigator.pop(context)` + `ref.invalidate(availableDevicesProvider)` no pai via callback ou usando `ref` do próprio sheet
- Erro: `SnackBar` com `e.message` do backend (padrão `DioException` do projeto)

### `SmsSendSheet` — `ConsumerStatefulWidget`

Modal bottom sheet aberto ao tocar em um card de device.

**Inicialização (`initState`):**
- Carrega `getSmsTemplates()` e `getBatchTemplates()` em paralelo
- Guarda `_isLoadingTemplates = true` até ambos resolverem

**Layout:**
- Header: nome + IMEI do device
- `TabBar` com duas abas: **Template** | **Batch**
- `TabBarView` correspondente

**Estado de carregamento dos templates:**
- Enquanto `_isLoadingTemplates`: `CircularProgressIndicator` no body da aba ativa
- Se erro ao carregar: mensagem + botão "Tentar novamente"

**Aba Template:**
- `ListView` de `SmsTemplate`
- Toque → expande preview da mensagem + botão "Enviar"
- Envio: `_isSending = true` → `sendSms(device.id!, template.id)` → SnackBar sucesso/erro
- `device.id` é `int?` no modelo, mas devices retornados por `getAvailableDevices` sempre têm ID do Traccar. Usar `device.id!`. Se null (caso patológico), exibir SnackBar "Device sem ID, não é possível enviar SMS" e retornar.

**Aba Batch:**
- `ListView` de `BatchTemplate`
- Exibe nome e `templateIds.length` (quantidade de SMSs na sequência)
- Toque → botão "Enviar sequência"
- Envio: `_isSending = true` → `sendBatchSms(device.id!, batchTemplate.id)` → SnackBar sucesso/erro
- Mesma regra de null-safety: guard `device.id == null` com SnackBar antes do envio.

**Tratamento de erros no envio:**
- `DioException` com resposta 4xx: exibir `e.response?.data['message'] ?? e.response?.data['error'] ?? 'Erro no servidor.'` (padrão do projeto)
- `DioException` sem resposta: `'Erro de Conexão. Verifique sua rede.'`
- Backend Telecom indisponível (503): `'Módulo Telecom indisponível'`

---

## Pontos de entrada

| Tela | Tipo de widget | Localização do botão | Ícone |
|------|---------------|----------------------|-------|
| `WorkOrderListScreen` | `ConsumerWidget` | AppBar actions | `Icons.router` |
| `WorkOrderExecutionScreen` | `ConsumerStatefulWidget` | AppBar actions | `Icons.router` |

Ambos navegam para a mesma `DevicesScreen` via `Navigator.push(MaterialPageRoute(...))`.

---

## Modelos de dados

### `SmsTemplate` (novo — `lib/features/work_orders/domain/sms_template.dart`)

```dart
class SmsTemplate {
  final int id;
  final String titulo;
  final String mensagem;

  SmsTemplate.fromJson(Map<String, dynamic> json)
      : id = json['id'],
        titulo = json['titulo'],
        mensagem = json['mensagem'];
}
```

### `BatchTemplate` (mesmo arquivo)

```dart
class BatchTemplate {
  final int id;
  final String nome;
  final List<int> templateIds; // usado para exibir contagem (templateIds.length)
  final int delayEntreSmS;     // segundos entre cada SMS

  BatchTemplate.fromJson(Map<String, dynamic> json)
      : id = json['id'],
        nome = json['nome'],
        templateIds = List<int>.from(json['template_ids'] ?? []),
        delayEntreSmS = json['delay_entre_sms'] ?? 0;
}
```

> `templateIds` é usado apenas para `templateIds.length` na UI (quantidade de SMSs da sequência).

---

## Tratamento de erros — resumo

| Situação | Comportamento |
|----------|--------------|
| Falha ao carregar lista de devices | Mensagem inline + botão retry |
| Falha ao cadastrar device | SnackBar com mensagem do backend |
| Falha ao carregar templates | Mensagem inline na aba + botão retry |
| Envio SMS 4xx | SnackBar com `response.data['message']` |
| Envio SMS sem rede | SnackBar: "Erro de Conexão. Verifique sua rede." |
| Telecom indisponível (503) | SnackBar: "Módulo Telecom indisponível" |

---

## Fora do escopo

- Histórico de SMS enviados
- Criação/edição de templates dentro do app
- Reset de simcard
- Filtros avançados na lista de devices
- Vincular device a cliente específico (`linkDevice` existente)
