# Guia de Implementação: App do Técnico (Flutter)

Este documento detalha como o App Flutter deve interagir com o backend do OSSys durante a execução em campo.

## 1. Configuração Inicial
*   **Base URL:** `http://seu-ip-servidor:3888`
*   **Pacotes Recomendados:** `dio` (HTTP), `image_picker` (Câmera), `signature` (Canvas de Assinatura), `qr_code_scanner`.

## 2. Fluxo de Trabalho do Técnico

### A. Autenticação
*   **Endpoint:** `POST /traccar-api/login`
*   **Payload:** `{ "email": "...", "password": "..." }`
*   **Dica:** Armazene o ID do usuário logado localmente para filtrar suas OS.

### B. Minhas Tarefas
*   **Endpoint:** `GET /os-api/work-orders?technician_id=MEU_ID`
*   **Filtro:** Exibir apenas OS onde `status !== 'COMPLETED'`.

### C. Execução da OS
1.  **Vincular Dispositivo (Opcional):**
    *   Use o Scanner de QR Code para pegar o IMEI.
    *   Chame `POST /traccar-api/link-device` com `{ "uniqueId": IMEI, "userId": customer_id }`.
2.  **Preencher Checklist:**
    *   Chame `POST /os-api/checklist` com o JSON dos itens.
    *   Este endpoint suporta salvamento parcial (pode ser chamado várias vezes).
3.  **Fotos Comprobatórias:**
    *   Use `POST /os-api/work-orders/:id/photos`.
    *   Envie como `MultipartFile` no campo `photos`.
4.  **Assinatura do Cliente:**
    *   Capture a assinatura no Canvas e envie para `POST /os-api/work-orders/:id/signature`.
    *   Campo form-data: `signature`.
5.  **Finalização:**
    *   Chame `PATCH /os-api/work-orders/:id/status` com `{"status": "COMPLETED"}`.
    *   *Nota: O backend bloqueará esta ação se o checklist não tiver sido enviado.*

## 3. Considerações de Campo
*   Implemente **Offline First**: Salve o checklist localmente (SQLite/Isar) e sincronize quando houver internet.
*   **Compressão de Imagem:** Comprima as fotos antes do upload para economizar dados móveis.


