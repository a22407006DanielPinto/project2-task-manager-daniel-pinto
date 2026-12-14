# Task Manager

Aplicação Flutter de gestão de tarefas com sincronização em tempo real através do **Cloud Firestore**.

**Autor:** Daniel Pinto (a22407006)

---

## Funcionalidades

- **Criar** tarefas com título, descrição, categoria, prioridade e data limite
- **Ver** todas as tarefas em tempo real (`StreamBuilder`)
- **Editar** tarefas, com o formulário já preenchido e confirmação antes de guardar
- **Apagar** tarefas, com diálogo de confirmação
- **Marcar como concluída/pendente** através de uma checkbox
- **Filtrar** por estado: Todas / Pendentes / Concluídas
- Indicadores visuais: cor da prioridade, ícone da categoria e etiqueta da data ("Hoje", "Amanhã", "Atrasada")
- **Tempo atual em Lisboa** obtido de uma API externa (Open-Meteo)
- Layout adaptado à orientação vertical e horizontal

## Ecrãs

| Ecrã | Descrição |
|---|---|
| **Lista** (`task_list_screen.dart`) | Cartão do tempo, filtros e lista de tarefas em tempo real. Botão + para criar. |
| **Adicionar/Editar** (`add_edit_task_screen.dart`) | Formulário reutilizado para criar e editar, com validação. |
| **Detalhe** (`task_detail_screen.dart`) | Toda a informação da tarefa, com ações de editar, apagar e concluir. |

## Estrutura do projeto

```
lib/
├── main.dart                     # Inicialização do Firebase e do Provider
├── models/
│   ├── task.dart                 # Modelo Task (fromFirestore / toFirestore)
│   └── weather.dart              # Modelo Weather (fromJson)
├── services/
│   ├── firestore_service.dart    # CRUD no Firestore + tratamento de erros
│   └── weather_service.dart      # Pedido HTTP à API Open-Meteo
├── providers/
│   └── task_provider.dart        # Estado partilhado (filtro + operações)
├── screens/
│   ├── task_list_screen.dart
│   ├── add_edit_task_screen.dart
│   └── task_detail_screen.dart
├── widgets/
│   ├── task_card.dart            # Cartão de uma tarefa
│   ├── due_date_badge.dart       # Etiqueta da data limite
│   ├── weather_card.dart         # Cartão do tempo
│   ├── message_view.dart         # Estados vazios e de erro
│   └── dialogs.dart              # Diálogos de confirmação e erro
└── utils/
    └── formatters.dart           # Formatação de datas
```

## Gestão de estado

- **Provider** (`TaskProvider`): guarda o filtro selecionado e centraliza as operações no Firestore, porque são usados por vários ecrãs.
- **setState**: usado no estado local de cada widget, por exemplo os campos do formulário, o indicador "a guardar" e o cartão do tempo.
- Todos os `TextEditingController` são libertados no `dispose()`.

## Firestore

**Coleção:** `tasks`

| Campo | Tipo | Descrição |
|---|---|---|
| `title` | string | Título da tarefa |
| `description` | string | Descrição |
| `category` | string | `school`, `personal` ou `work` |
| `priority` | string | `low`, `medium` ou `high` |
| `dueDate` | timestamp | Data limite |
| `isCompleted` | boolean | Estado da tarefa |
| `createdAt` | timestamp | Data de criação (definida pelo servidor) |

**Queries utilizadas:**
- `orderBy('dueDate')`: ordena pela data limite
- `where('isCompleted', isEqualTo: ...)`: filtros Pendentes/Concluídas
- `limit(100)`: limita o número de documentos lidos

Os filtros exigem um **índice composto** (`isCompleted` ↑ + `dueDate` ↑), criado na consola do Firebase.

## API externa: Open-Meteo

- **Endpoint:** `https://api.open-meteo.com/v1/forecast?latitude=38.72&longitude=-9.14&current_weather=true`
- **Porquê:** é gratuita, não precisa de chave e faz sentido num gestor de tarefas, porque o tempo ajuda a planear tarefas ao ar livre. Foi uma das APIs sugeridas no enunciado para este tema.
- **Dados mostrados:** temperatura, estado do tempo (convertido a partir do código WMO) e velocidade do vento.
- **Erros:** sem internet ou com uma resposta inválida, o cartão mostra uma mensagem e um botão para tentar outra vez.

## Tratamento de erros

- **Rede:** as escritas têm um timeout de 10 segundos. Sem internet, o utilizador é avisado e o Firestore sincroniza a alteração quando a ligação voltar.
- **Firestore:** os erros (`permission-denied`, `unavailable`, `not-found`...) são convertidos em mensagens simples.
- **Validação:** campos obrigatórios, tamanho mínimo e máximo do título e datas passadas bloqueadas.
- **Carregamento:** indicadores de progresso em todas as operações assíncronas.
- **Estados vazios:** mensagens adaptadas a cada filtro.

## Como executar

1. `flutter pub get`
2. Configurar o Firebase com `flutterfire configure` (gera `lib/firebase_options.dart`)
3. Criar o índice composto na coleção `tasks` (`isCompleted` ↑, `dueDate` ↑)
4. `flutter run`

**Testes:** `flutter test`

## Dependências

- `firebase_core: ^4.2.0`
- `cloud_firestore: ^6.0.3`
- `provider: ^6.0.0`
- `http: ^1.1.0`