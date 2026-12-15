# ✅ Task Manager – Projeto 2

> **Organiza as tuas tarefas, com o tempo a teu favor.**

**Unidade Curricular:** Sistemas Móveis Empresariais – Universidade Lusófona<br>
**Aluno:** Daniel Pinto (a22407006)<br>
**Tema:** Task Manager

🎬 **Vídeo de demonstração:** [https://youtu.be/ntn_t7jCdl0](https://youtu.be/ntn_t7jCdl0)

---

## 1. Project Overview (Visão geral)

O **Task Manager** é uma aplicação Flutter para gerir tarefas pessoais, escolares e de trabalho, desenvolvida como continuação do Projeto 1. Nesta versão, a app passou de uma lista partilhada para uma aplicação com **contas de utilizador**, em que cada pessoa vê apenas os seus dados.

O utilizador pode criar conta com **email e password** ou entrar com a **conta Google**. Cada tarefa tem título, descrição, categoria, prioridade e data limite. Pode também ter **subtarefas** com barra de progresso e uma **imagem** tirada com a câmara ou escolhida da galeria. As imagens são comprimidas antes do envio e guardadas no **Firebase Storage**, numa pasta própria de cada utilizador, e são apagadas automaticamente quando a tarefa é apagada.

A app integra a API **Open-Meteo** com três endpoints: o tempo atual na cidade escolhida, a previsão de 7 dias e a pesquisa de cidades. A previsão entra no fluxo de criação de tarefas: o botão **"Sugerir melhor dia"** mostra os próximos dias, destaca o que tem menos probabilidade de chuva e, com um toque, usa esse dia como data limite. As respostas da API ficam em cache no telemóvel, por isso a app continua a mostrar o tempo sem internet.

Para proteger os dados, a app pode ser bloqueada com **Face ID**. Tem ainda **modo escuro**, perfil com foto, definições guardadas na conta e regras de segurança no Firestore e no Storage que impedem um utilizador de aceder aos dados de outro.

### Screenshots

| Login | Lista | Detalhe | Formulário | Melhor dia |
|:---:|:---:|:---:|:---:|:---:|
| <img src="screenshots/01_login.png" width="160"> | <img src="screenshots/02_lista.png" width="160"> | <img src="screenshots/03_detalhe.png" width="160"> | <img src="screenshots/04_formulario.png" width="160"> | <img src="screenshots/05_melhor_dia.png" width="160"> |

| Pesquisa de cidade | Perfil | Definições | Face ID | Modo escuro |
|:---:|:---:|:---:|:---:|:---:|
| <img src="screenshots/06_pesquisa_cidade.png" width="160"> | <img src="screenshots/07_perfil.png" width="160"> | <img src="screenshots/08_definicoes.png" width="160"> | <img src="screenshots/09_face_id.png" width="160"> | <img src="screenshots/10_modo_escuro.png" width="160"> |

---

## 2. Features List (Funcionalidades)

### Autenticação
- Registo com email e password (validação do nome, do email e da password, com confirmação)
- Envio de email de verificação no registo, com opção de o reenviar no perfil
- Login com email e password
- Login com **Google**
- Recuperação de password por email
- Sessão persistente: a app abre já com sessão iniciada
- `StreamBuilder` sobre `authStateChanges` para escolher entre o login e a app
- Ecrã de perfil com foto, nome, email, método de login, email verificado, data de criação da conta e último login
- Terminar sessão, com confirmação
- Erros do Firebase traduzidos para mensagens simples em português

### Tarefas (Firestore)
- Criar, ver, editar e apagar tarefas, com atualização em tempo real (`StreamBuilder`)
- Filtros Todas / Pendentes / Concluídas (queries com `where`, `orderBy` e `limit`)
- **Subtarefas** (até 10 por tarefa) com barra de progresso
- **Transação** (`runTransaction`) para marcar ou desmarcar subtarefas sem perder alterações simultâneas
- **Batch write** para apagar todas as tarefas concluídas de uma vez
- Indicador de data: "Hoje", "Amanhã" e "Atrasada"
- Funciona offline: as alterações ficam em fila e sincronizam quando a internet volta

### Imagens (Firebase Storage)
- Imagem em cada tarefa e foto de perfil
- **Barra de progresso** durante o upload (percentagem no formulário, círculo à volta da foto de perfil)
- **Compressão** antes do envio (máximo 1080 px e qualidade 70%)
- Pastas por utilizador: `users/{uid}/...`
- Limpeza de ficheiros órfãos: a imagem é apagada ao apagar a tarefa, ao removê-la ou trocá-la, e ao usar "Apagar concluídas"
- Mensagens de erro no upload (sem internet, sem permissão, espaço esgotado)

### Funcionalidades nativas
1. **Câmara e galeria** (`image_picker`): tirar uma foto ou escolher da galeria, com pedido de permissão e mensagens quando o acesso é negado ou a câmara não existe
2. **Face ID** (`local_auth`): bloqueio da app ao abrir e quando volta do segundo plano, ativado nas Definições. Como alternativa, o ecrã de bloqueio permite terminar sessão e voltar a entrar com a password

### API do tempo (Open-Meteo)
- Tempo atual na cidade escolhida (cartão na lista de tarefas)
- Previsão de 7 dias, com o **melhor dia** (menor probabilidade de chuva) destacado
- **"Sugerir melhor dia"**: o dia escolhido passa a ser a data limite da tarefa
- Pesquisa de cidades por nome. A cidade fica guardada na conta
- **Cache local** com `shared_preferences` (30 min para o tempo, 7 dias para as cidades) e dados antigos com aviso quando não há internet
- **Rate limit** na app (máx. 10 pedidos/minuto), *debounce* de 600 ms na pesquisa e tratamento do erro HTTP **429**

### Definições e bónus
- **Modo escuro** (Sistema / Claro / Escuro), guardado na conta
- Escolha da cidade do tempo
- Ativar ou desativar o Face ID (guardado só no telemóvel)
- Layout adaptado ao modo horizontal

### Serviços Firebase usados
Firebase Authentication · Cloud Firestore · Firebase Storage

---

## 3. Architecture (Arquitetura)

### Estrutura de pastas

```
lib/
├── main.dart                  # Firebase, MultiProvider e temas claro/escuro
├── firebase_options.dart      # Gerado pelo FlutterFire CLI
├── models/                    # Dados (sem lógica de Firebase)
│   ├── task.dart              # Tarefa + enums de categoria e prioridade
│   ├── subtask.dart
│   ├── user_profile.dart
│   ├── app_settings.dart      # Tema + cidade
│   ├── city.dart
│   └── weather.dart           # Tempo atual + previsão diária
├── services/                  # Comunicação com o exterior (sem UI)
│   ├── auth_service.dart      # Firebase Auth + Google Sign-In
│   ├── firestore_service.dart # Tarefas, perfil, definições, batch e transação
│   ├── storage_service.dart   # Upload/remoção de imagens
│   ├── image_service.dart     # Câmara e galeria (nativo)
│   ├── biometric_service.dart # Face ID (nativo)
│   └── weather_service.dart   # 3 endpoints, cache e rate limit
├── providers/                 # Estado da app (Provider)
│   ├── auth_provider.dart     # AuthProvider
│   ├── task_provider.dart     # DataProvider (tarefas)
│   └── settings_provider.dart # SettingsProvider
├── screens/
│   ├── auth/                  # auth_gate, lock_gate, login, registo
│   ├── profile/               # profile_screen
│   ├── settings/              # settings_screen, city_search_screen
│   ├── task_list_screen.dart
│   ├── task_detail_screen.dart
│   └── add_edit_task_screen.dart
├── widgets/                   # Componentes reutilizáveis
│   ├── task_card.dart, due_date_badge.dart, weather_card.dart
│   ├── forecast_sheet.dart, image_source_sheet.dart
│   ├── password_field.dart, message_view.dart, dialogs.dart
└── utils/
    ├── validators.dart
    └── formatters.dart
firebase_rules/
├── firestore.rules
└── storage.rules
screenshots/
```

### Gestão de estado
A app usa **Provider** com 3 providers:

| Provider | Responsabilidade |
|---|---|
| `AuthProvider` | Utilizador atual, login/registo/logout, foto de perfil |
| `TaskProvider` (*DataProvider*) | Tarefas, filtro ativo, subtarefas, imagens das tarefas |
| `SettingsProvider` | Tema, cidade do tempo e bloqueio com Face ID |

O `TaskProvider` e o `SettingsProvider` são criados com `ChangeNotifierProxyProvider` a partir do `AuthProvider`. Quando o utilizador muda (login, logout ou outra conta), os providers são criados de novo com o novo `uid`, por isso nunca aparecem dados de outra conta.

O estado que só interessa a um ecrã (por exemplo, os campos do formulário) usa `setState`.

### Padrões usados
- **Separação por camadas:** ecrãs → providers → services → Firebase/API. Os ecrãs não falam diretamente com o Firebase.
- **Service layer:** cada serviço trata de uma coisa e converte os erros numa `AppException` com uma mensagem pronta a mostrar.
- **Observer:** `ChangeNotifier` + `notifyListeners`, e `Stream`s do Firestore com `StreamBuilder`.
- **Gates:** `AuthGate` (login ou app) e `LockGate` (Face ID antes do conteúdo).
- **Cache-aside** na API do tempo: primeiro lê a cache; se estiver velha, pede à API e guarda a resposta.

### Diagrama

```mermaid
flowchart TD
    UI[Screens e Widgets] --> P[Providers<br/>Auth · Task · Settings]
    UI --> WS
    P --> AS[AuthService]
    P --> FS[FirestoreService]
    P --> SS[StorageService]
    P --> BS[BiometricService]
    UI --> IS[ImageService]
    AS --> FA[(Firebase Auth<br/>+ Google)]
    FS --> FF[(Cloud Firestore)]
    SS --> FST[(Firebase Storage)]
    BS --> FID[Face ID]
    IS --> CAM[Câmara / Galeria]
    WS[WeatherService] --> API[(Open-Meteo API)]
    WS --> C[(Cache local<br/>shared_preferences)]
```

---

## 4. Setup Instructions (Instalação)

### Pré-requisitos
- Flutter **3.47.4** (Dart **3.13.3**)
- Xcode e CocoaPods (para iOS) e/ou Android Studio
- Conta Firebase (plano **Blaze**, obrigatório para usar o Storage)
- Firebase CLI e FlutterFire CLI: `dart pub global activate flutterfire_cli`

### Configurar o Firebase
1. Criar um projeto na [consola do Firebase](https://console.firebase.google.com).
2. **Authentication → Método de login:** ativar **Email/password** e **Google**.
3. **Firestore Database:** criar a base de dados em modo de produção.
4. **Storage:** criar o bucket (requer o plano Blaze).
5. **Firestore → Índices:** criar um índice composto na coleção `tasks` com `isCompleted` (ascendente) + `dueDate` (ascendente), usado pelos filtros.
6. **Regras:** publicar `firebase_rules/firestore.rules` em *Firestore → Regras* e `firebase_rules/storage.rules` em *Storage → Regras*.
7. Ligar a app ao projeto:
   ```bash
   flutterfire configure --project=<id-do-projeto>
   ```
8. **iOS (Google Sign-In):** em `ios/Runner/Info.plist`, o URL scheme em `CFBundleURLTypes` tem de ser o `REVERSED_CLIENT_ID` do `GoogleService-Info.plist`.

### Correr a app
```bash
git clone https://github.com/a22407006DanielPinto/project2-task-manager-daniel-pinto.git
cd project2-task-manager-daniel-pinto
flutter pub get
flutter run
```

### Configuração do ambiente
- A API Open-Meteo é pública e **não precisa de chave**.
- A configuração do Firebase está em `lib/firebase_options.dart` (gerado pelo FlutterFire). Para usar outro projeto Firebase, basta voltar a correr `flutterfire configure`.
- **Testar no simulador iOS:**
    - Face ID: *Device → Face ID → Enrolled*, e depois *Authorized / Unauthorized with Face ID* quando aparece o pedido.
    - Imagens: o simulador não tem câmara, por isso usa-se a galeria. Também se podem arrastar imagens do Mac para o simulador.

---

## 5. Firebase Configuration

### Estrutura do Firestore
```
users/
  {userId}/                      # perfil
    name, email, photoUrl, avatarUrl, providers, updatedAt
    tasks/
      {taskId}/
        title: string
        description: string
        category: "school" | "personal" | "work"
        priority: "low" | "medium" | "high"
        dueDate: timestamp
        isCompleted: boolean
        subtasks: [ { title: string, isDone: boolean } ]
        imageUrl: string | null
        imagePath: string | null   # caminho no Storage (para apagar)
        createdAt: timestamp
    settings/
      preferences/
        themeMode: "system" | "light" | "dark"
        city: { name, region, country, latitude, longitude }
```

### Organização do Storage
```
users/
  {userId}/
    profile/
      avatar.jpg
    tasks/
      {taskId}/
        image.jpg
```
O ID da tarefa é gerado **antes** de a gravar (`newTaskId()`), para a imagem ir logo para a pasta certa.

### Regras de segurança

**Firestore** (`firebase_rules/firestore.rules`)
- `isOwner(userId)`: só passa se `request.auth.uid == userId`. Sem sessão, nada é permitido.
- `users/{userId}` e `settings`: leitura e escrita só pelo dono.
- `tasks`: leitura e remoção só pelo dono. Criar e editar exigem ser o dono **e** que os dados sejam válidos (`isValidTask`):
    - título entre 3 e 50 caracteres
    - descrição até 300 caracteres
    - categoria e prioridade com valores permitidos
    - `dueDate` do tipo timestamp
    - `isCompleted` booleano

**Storage** (`firebase_rules/storage.rules`)
- Cada utilizador só lê e apaga ficheiros dentro de `users/{o seu uid}/`.
- Enviar ficheiros só é permitido ao dono, **só imagens** (`image/*`) e **até 5 MB**.

As regras foram testadas no *Laboratório de testes de regras* da consola. Um utilizador `xyz` a ler `users/abc/tasks/x` fica **negado**, e o utilizador `abc` fica **permitido**.

---

## 6. API Documentation

**API:** [Open-Meteo](https://open-meteo.com): gratuita e sem chave.

| # | Endpoint | Uso na app |
|---|---|---|
| 1 | `GET https://api.open-meteo.com/v1/forecast?latitude={lat}&longitude={lon}&current_weather=true` | Cartão do tempo na lista |
| 2 | `GET https://api.open-meteo.com/v1/forecast?latitude={lat}&longitude={lon}&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max&timezone=auto&forecast_days=7` | Previsão de 7 dias e "Sugerir melhor dia" |
| 3 | `GET https://geocoding-api.open-meteo.com/v1/search?name={cidade}&count=5&language=pt&format=json` | Pesquisa de cidades nas Definições |

### Exemplos de respostas (resumidas)

**1. Tempo atual**
```json
{
  "latitude": 38.68,
  "longitude": -8.9,
  "current_weather": {
    "temperature": 16.0,
    "windspeed": 8.0,
    "weathercode": 3
  }
}
```

**2. Previsão diária**
```json
{
  "daily": {
    "time": ["2026-12-15", "2026-12-16", "2026-12-17"],
    "weather_code": [45, 80, 80],
    "temperature_2m_max": [16.0, 16.0, 14.0],
    "temperature_2m_min": [4.0, 10.0, 9.0],
    "precipitation_probability_max": [0, 98, 53]
  }
}
```

**3. Pesquisa de cidades**
```json
{
  "results": [
    {
      "name": "Porto",
      "latitude": 41.15,
      "longitude": -8.61,
      "country": "Portugal",
      "admin1": "Distrito do Porto"
    }
  ]
}
```
Quando não há resultados, a API não envia o campo `results` e a app mostra "Nenhuma cidade encontrada."

### Cache, rate limit e erros
- Cada resposta é guardada em `shared_preferences` com a hora. É usada sem pedir de novo durante **30 min** (tempo) ou **7 dias** (cidades).
- Se o pedido falhar e houver dados guardados, a app mostra-os com o aviso "Dados guardados há X min".
- No máximo **10 pedidos por minuto** na app. A pesquisa só pede quando o utilizador pára de escrever (600 ms).
- Erros tratados: HTTP **429**, outros códigos diferentes de 200, timeout (10 s), sem rede e JSON inválido.

---

## 7. Technologies Used

| Tecnologia | Versão |
|---|---|
| Flutter | 3.47.4 (stable) |
| Dart | 3.13.3 |

| Pacote | Versão | Para quê |
|---|---|---|
| `firebase_core` | ^4.2.0 | Inicializar o Firebase |
| `firebase_auth` | ^6.7.1 | Autenticação |
| `google_sign_in` | ^7.2.0 | Login com Google |
| `cloud_firestore` | ^6.0.3 | Base de dados |
| `firebase_storage` | ^13.6.1 | Imagens |
| `provider` | ^6.0.0 | Gestão de estado |
| `http` | ^1.1.0 | Pedidos à API |
| `image_picker` | ^1.2.4 | Câmara e galeria |
| `local_auth` | ^3.0.3 | Face ID |
| `shared_preferences` | ^2.5.6 | Cache da API e preferência do Face ID |
| `flutter_lints` | ^6.0.0 | Boas práticas (dev) |

**Firebase:** Authentication, Cloud Firestore, Storage<br>
**Nativo:** câmara/galeria, Face ID<br>
**Testado em:** simulador iPhone 18 Pro (iOS 27)

---

## 8. Challenges & Solutions (Desafios e soluções)

| Desafio | Solução | O que aprendi |
|---|---|---|
| O Firebase Storage exige o plano Blaze | Ativei o período de teste gratuito e criei um alerta de orçamento de 1 € | Os serviços cloud têm custos e convém controlá-los desde o início |
| Depois de publicar regras, a app mostrava "Sem permissão" | As regras do Storage tinham sido coladas no separador do Firestore. Repus as regras certas em cada serviço e guardei-as em ficheiros separados em `firebase_rules/` | Firestore e Storage têm regras e sintaxe diferentes (`cloud.firestore` vs `firebase.storage`) |
| A imagem de uma tarefa nova precisa do ID da tarefa, que ainda não existe | Gerar o ID antes de gravar com `collection.doc().id` | O Firestore permite criar IDs sem criar o documento |
| No iOS, remover a foto de perfil não limpava o `photoURL` do Firebase Auth | Passei a guardar a foto escolhida na app em `users/{uid}.avatarUrl` (Firestore). Sem ela, mostra a foto do Google ou a inicial | Testar no dispositivo e não confiar só na documentação |
| Imagens grandes tornavam o upload lento | Compressão no `image_picker` (máx. 1080 px e qualidade 70%). Uma foto de vários MB fica com cerca de 400 KB | Otimizar antes de enviar poupa tempo e espaço |
| Transações não funcionam offline | Marquei-as como operações que precisam de internet e mostro uma mensagem clara. As outras alterações ficam em fila | Diferença entre escritas normais (em fila offline) e transações (precisam do servidor) |
| O mesmo email com Google e com password | O Firebase mantém uma conta por email. Usei outro email para testar o registo com password | Como o Firebase liga os métodos de login |
| Com o Face ID ativo, ecrãs abertos (ex.: perfil) ficavam visíveis ao voltar à app | Ao ir para segundo plano, a app fecha os ecrãs abertos (`popUntil`) e volta a bloquear | Ciclo de vida da app (`AppLifecycleState`) |
| Muitos pedidos à API na pesquisa de cidades | *Debounce* de 600 ms, cache de 7 dias e limite de 10 pedidos/minuto | Rate limit também se faz do lado do cliente |

---

## 9. Future Enhancements (Melhorias futuras)

**Com mais tempo, adicionaria:**
- **Lembretes por localização** (GPS + notificações) para tarefas num local
- **Tarefas partilhadas** com outros utilizadores
- **Projetos** para agrupar tarefas, e várias imagens ou documentos por tarefa
- **Notificações** de tarefas a acabar o prazo
- Reagendar automaticamente tarefas ao ar livre quando a previsão indica chuva
- Pesquisa de tarefas por texto e paginação da lista

**Limitações conhecidas:**
- Testada principalmente no simulador iOS. O login Google em Android não foi testado.
- Uma imagem por tarefa.
- O "melhor dia" usa só a probabilidade de chuva.
- A previsão só cobre os próximos 7 dias.
- A preferência do Face ID fica guardada só no telemóvel (de propósito, porque a biometria é do aparelho).

---

## 10. Credits (Créditos)

- **API:** [Open-Meteo](https://open-meteo.com): tempo, previsão e geocoding (dados sob licença CC BY 4.0)
- **Firebase:** [documentação do Firebase](https://firebase.google.com/docs) e [FlutterFire](https://firebase.flutter.dev)
- **Pacotes:** [pub.dev](https://pub.dev) (documentação de `image_picker`, `local_auth`, `google_sign_in`, `shared_preferences`)
- **Ícones:** Material Icons (incluídos no Flutter)
- **Imagens de teste:** fotografias de exemplo do simulador iOS
- **Tutoriais:** Labs 1–7 de Sistemas Móveis Empresariais (ULHT) e a [documentação do Flutter](https://docs.flutter.dev)
- **Assistência de IA:** Claude (Anthropic), usado como apoio na explicação de conceitos, revisão de código e resolução de erros
