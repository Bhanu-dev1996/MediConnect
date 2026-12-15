# Healora — Phase 6: Medical Records & Documents

Portfolio only; fictional data. Flutter/Dart, Riverpod, GoRouter, Dio, FastAPI, Supabase Auth/PostgreSQL/Storage. Consolidated implementation specification, not verbatim prompts or tested code. P6-07–12 and P6-16–19 are condensed/reconstructed from available workflow context; verify against original prompts before implementation.

## Master flow
```mermaid
flowchart TD
 A[Records tab] --> B[All records]
 A --> C[Categories]
 A --> D[Search]
 C --> B
 B --> E[Filter and sort]
 D --> E
 A --> F[New record]
 F --> G[Source picker]
 G --> H[Camera or files or gallery]
 H --> I[Preview]
 I --> J[Information]
 J --> K[Review]
 K --> L[Upload progress]
 L --> M[Success]
 M --> N[Record details]
 B --> N
 D --> N
 A --> O[Timeline]
 O --> N
 N --> P[PDF or image viewer]
 N --> Q[Edit metadata]
 N --> R[Share or download]
 N --> S[Delete confirmation]
 S --> T[Pending cleanup]
 A --> U[Storage dashboard]
 U --> V[Large documents]
 V --> N
 U --> T
 U --> W[Incomplete uploads]
 U --> X[Local cache cleanup]
```
## Upload state flow
```mermaid
flowchart LR
 A[Draft] --> B[Validate]
 B --> C[Reserve quota]
 C --> D[Stage files]
 D --> E[Finalize atomically]
 E --> F[Active record]
 D --> G[Retry or cancel]
 G --> H[Reconcile session]
 H --> D
 H --> I[Cleanup]
```
## Storage lifecycle
```mermaid
flowchart LR
 A[Available] --> B[Reserved]
 B --> C[Staged]
 C --> D[Active]
 C --> E[Pending cleanup]
 D --> E
 E --> A
 B --> A
```
Static routes before dynamic record ID. IDs only in viewer routes, never signed URLs. Preserve originating filters/scroll; success back to dashboard; delete back to active collection. Nested screens hide bottom navigation. Storage large documents route `/records/storage/large-documents`. Review route `/records/new/review`.
