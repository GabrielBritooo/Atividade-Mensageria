# Atividade individual 2: Mensageria

Infraestrutura de Software · ADS · CESAR School · 2026.2

Comunicação assíncrona com fila compatível com o Amazon SQS: um **produtor** publica pedidos de guia de transporte do Rota Vital e **consumidores** retiram, processam e só então confirmam (apagam) cada mensagem.

- **Vídeo (2 min 56 s):** [video/demo-mensageria.mp4](video/demo-mensageria.mp4) (gravação real do terminal; detalhes na seção [Vídeo](#vídeo))

## Caminho escolhido

**Caminho A: ElasticMQ local (Docker).** O ElasticMQ implementa a mesma API do SQS, então o código usa o `boto3` normalmente e só o endereço (`endpoint_url`) aponta para `http://localhost:9324`. Não precisa de conta na AWS nem cartão.

Para rodar no Amazon SQS de verdade (Caminho B), basta exportar `SQS_ENDPOINT=""` e ter as credenciais configuradas com `aws configure`: o código passa a criar o cliente sem `endpoint_url` e sem chaves fixas.

## Estrutura

```
.
├── consumidor.py           # retira, processa, e só depois apaga
├── produtor.py             # publica 20 pedidos válidos + 1 inválido
├── requirements.txt
├── ROTEIRO-VIDEO.md        # roteiro do vídeo (para regravar manualmente)
├── video/                  # vídeo da demonstração (.mp4) e gravação original (.cast)
├── scripts/
│   ├── criar_filas.sh      # cria guias (VT=15s), guias-dlq e guias-com-dlq
│   ├── gerar_prints.py     # transforma as saídas .txt em .png
│   └── video/              # script que conduz a gravação do vídeo (tmux + asciinema)
└── evidencias/             # saídas reais dos comandos (.txt) e prints (.png)
```

## Como rodar

Pré-requisitos: Docker, AWS CLI v2, Python 3.12+.

```bash
# 1. Dependências Python
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt

# 2. Subir o ElasticMQ (deixar este terminal aberto)
docker run --rm -p 9324:9324 -p 9325:9325 softwaremill/elasticmq-native

# 3. Em outro terminal: criar as filas
./scripts/criar_filas.sh
```

O script usa credenciais falsas (`AWS_ACCESS_KEY_ID=x`, o ElasticMQ aceita qualquer valor) e cria:

| Fila | Para quê |
|---|---|
| `guias` | fila principal, `VisibilityTimeout=15` |
| `guias-dlq` | fila de mensagens mortas (opcional) |
| `guias-com-dlq` | mesma configuração, com `RedrivePolicy` `maxReceiveCount=3` apontando para `guias-dlq` |

A interface web do ElasticMQ fica em http://localhost:9325 e mostra as filas e as contagens de mensagens.

### Experimento 1: um consumidor

```bash
python consumidor.py      # terminal 1
python produtor.py        # terminal 2
```

### Experimento 2: dois consumidores

Parar o consumidor (Ctrl+C), limpar a fila para tirar a inválida que sobrou e abrir dois consumidores:

```bash
aws sqs purge-queue --queue-url http://localhost:9324/000000000000/guias \
  --endpoint-url http://localhost:9324

python consumidor.py      # terminal 1 (consumidor A)
python consumidor.py      # terminal 2 (consumidor B)
python produtor.py        # terminal 3
```

### Opcional: DLQ

```bash
QUEUE_NAME=guias-com-dlq python consumidor.py
QUEUE_NAME=guias-com-dlq python produtor.py

# depois de ~45 s, a inválida está na DLQ:
aws sqs receive-message --queue-url http://localhost:9324/000000000000/guias-dlq \
  --attribute-names ApproximateReceiveCount --endpoint-url http://localhost:9324
```

## Evidências

Todas as saídas abaixo são reais, capturadas durante a execução (arquivos `.txt` em `evidencias/`). Os `.png` foram gerados a partir desses mesmos `.txt` com `scripts/gerar_prints.py`.

### Fila no ar e criada com visibility timeout de 15 s

![Fila criada](evidencias/01-fila-criada.png)

### Produtor publicando 21 mensagens (20 válidas + 1 inválida)

![Produtor](evidencias/02-produtor.png)

### Um consumidor: 20 guias e a inválida voltando a cada 15 s

![Um consumidor](evidencias/02-um-consumidor.png)

Repare nos horários: `17:24:05`, `17:24:20`, `17:24:35`, `17:24:50`. A mensagem inválida volta exatamente a cada 15 s e o `ApproximateReceiveCount` sobe de 1 para 4.

### Dois consumidores dividindo o trabalho

Fila vazia antes do experimento:

![Purge](evidencias/03-purge.png)

| Consumidor A (PID 53493) | Consumidor B (PID 53494) |
|---|---|
| ![A](evidencias/03-consumidor-A.png) | ![B](evidencias/03-consumidor-B.png) |

Resultado: **10 guias para cada consumidor**. O A ficou com R-001, R-003, ..., R-019 e o B com R-002, R-004, ..., R-020. A inválida passou pelos dois: receive count 1 e 2 no A, 3 no B, 4 no A.

### Opcional: DLQ com maxReceiveCount=3

![DLQ consumidor](evidencias/04-dlq-consumidor.png)

![DLQ estado](evidencias/04-dlq-estado.png)

Depois da 3ª falha a mensagem não voltou mais para `guias-com-dlq` (fila zerada) e foi parar em `guias-dlq`.

## Vídeo

[video/demo-mensageria.mp4](video/demo-mensageria.mp4) mostra, numa única execução real com 4 painéis de terminal (ElasticMQ, comandos/produtor, consumidor A, consumidor B):

1. ElasticMQ subindo no Docker e a fila `guias` criada com `VisibilityTimeout=15`.
2. O trecho do `consumidor.py` que só chama `delete_message` depois de processar.
3. Dois consumidores (PIDs diferentes) dividindo as 21 mensagens. Nesta execução a divisão foi 11/9 e fora de ordem (por exemplo, o B pegou R-002, R-006, R-007), o que ilustra o *best-effort ordering* da fila padrão.
4. A mensagem inválida voltando a cada 15 s (17:42:32, 17:42:47, 17:43:02) com `ApproximateReceiveCount` subindo, e `ApproximateNumberOfMessagesNotVisible = 1` enquanto ela está invisível.
5. Opcional: a fila `guias-com-dlq` com `maxReceiveCount=3`. Depois da 3ª falha a inválida sai da fila principal e aparece na `guias-dlq`.

A barra inferior mostra o relógio, para dar para conferir os 15 s. Os comandos foram digitados por um script (`scripts/video/gravar.sh`) que controla o tmux e grava com o asciinema; a saída é 100% real. O `.cast` foi convertido em MP4 com `agg` + `ffmpeg`, a 1,04x para caber em 3 minutos (os horários impressos nos logs são os reais).

## Respostas

> As respostas abaixo foram escritas a partir do que observei nos experimentos.

**1. Por que o consumidor só apaga a mensagem depois de processar? O que aconteceria se apagasse antes?**

Porque o `delete_message` é a confirmação de que o trabalho foi feito. Enquanto a mensagem não é apagada, a fila ainda "lembra" dela e, se o consumidor travar ou der erro, ela volta depois do visibility timeout para alguém tentar de novo. Foi isso que aconteceu com a mensagem inválida: o `processar` lançou exceção, o `delete` não foi chamado e ela reapareceu. Se o consumidor apagasse antes de processar e caísse no meio (ou o processamento falhasse), a mensagem sumiria da fila sem a guia ter sido gerada. O pedido do hospital seria perdido em silêncio.

**2. Com dois consumidores, como as mensagens se dividiram? A ordem foi mantida? O que a documentação do SQS diz sobre ordem nas filas padrão?**

Dividiram meio a meio: 10 para cada um, intercaladas (A pegou as ímpares, B as pares). Cada mensagem foi entregue a um só consumidor, nenhuma guia saiu duplicada. Dentro de cada terminal a sequência ficou crescente, mas a ordem global não é garantida: os dois processam em paralelo, então não dá para afirmar que R-002 terminou depois de R-001. A documentação do SQS diz que a fila padrão faz **best-effort ordering**: ela tenta manter a ordem de envio, mas as mensagens podem chegar fora de ordem. Quem precisa de ordem estrita deve usar uma fila **FIFO** (com `MessageGroupId`).

**3. A fila padrão garante entrega pelo menos uma vez, e a mesma mensagem pode chegar duas vezes. O que isso exige do consumidor? Como vocês o tornariam idempotente?**

Exige que o consumidor aguente receber a mesma mensagem mais de uma vez sem gerar efeito duplicado (por exemplo, duas guias para a mesma requisição, ou duas ambulâncias). Para isso eu usaria o `requisicaoId` como chave de idempotência: antes de gerar a guia, o consumidor verifica numa tabela (banco ou Redis) se já existe guia para aquele ID. Se existir, só apaga a mensagem e segue. Melhor ainda é fazer isso com uma operação atômica, tipo `INSERT ... ON CONFLICT DO NOTHING` com `requisicaoId` como chave única, ou um `PutItem` condicional no DynamoDB, para dois consumidores não passarem pela checagem ao mesmo tempo.

**4. Expliquem o visibility timeout com o que viram na mensagem inválida. Para que serve uma DLQ?**

Quando um consumidor recebe uma mensagem, ela não sai da fila: fica **invisível** para os outros pelo tempo do visibility timeout (15 s aqui). Se o consumidor apagar dentro desse prazo, acabou. Se não apagar, ela volta a ficar visível. Na mensagem inválida deu para ver isso nos horários: falhou às 17:24:05, voltou às 17:24:20, 17:24:35, 17:24:50, sempre 15 s depois, com o `ApproximateReceiveCount` aumentando. Sem limite, ela ficaria voltando para sempre, gastando processamento (uma "poison message"). A DLQ resolve isso: com `maxReceiveCount=3`, depois da 3ª tentativa o SQS move a mensagem para a fila de mensagens mortas. A fila principal fica limpa e a mensagem problemática fica guardada para alguém investigar, corrigir e reprocessar.

**5. No Rota Vital, qual a diferença entre o hospital chamar a emissão de guia diretamente (síncrono) e passar por uma fila (assíncrono)? O que se ganha e o que se perde?**

No síncrono, o sistema do hospital chama o serviço de guias e fica esperando a resposta. Se o serviço estiver lento, fora do ar ou sobrecarregado, o hospital trava ou recebe erro e o pedido se perde, a não ser que o próprio hospital implemente retentativa. Com a fila, o hospital só publica o pedido e segue a vida; a fila guarda o pedido até um consumidor processar.

Ganhos: desacoplamento (hospital e serviço de guias não precisam estar no ar ao mesmo tempo), absorção de picos (a fila acumula e os consumidores processam no ritmo deles), escala horizontal (é só subir mais consumidores, como vimos com dois) e resiliência (falhou, a mensagem volta e é tentada de novo).

Perdas: o hospital não recebe a guia na hora, só a confirmação de que o pedido entrou na fila, então precisa de outro jeito de saber o resultado (consulta de status, callback ou notificação). Também entra a complexidade de lidar com mensagens duplicadas (idempotência), ordem não garantida, DLQ e monitoramento da fila. Para uma situação urgente, em que o hospital precisa da guia antes de liberar o paciente, o tempo extra e a consistência eventual precisam ser levados em conta.

## Uso de IA

Conforme a PO-CESAR-021 (uso permitido com declaração):

- **Ferramenta:** Claude Code (Anthropic).
- **Finalidade:** apoio na montagem do ambiente (instalação da AWS CLI, subida do ElasticMQ), adaptação do código do roteiro (timestamps nos logs, endpoint configurável por variável de ambiente para o Caminho B), script de criação das filas com DLQ, script que transforma as saídas em imagens, rascunho do README e gravação automatizada do vídeo (script que digita os comandos no terminal e grava a execução real).
- **Como validei:** rodei todos os experimentos e conferi as saídas reais que estão em `evidencias/`: 20 guias geradas, intervalo de 15 s entre as reentregas da inválida, divisão 10/10 entre os dois PIDs, e a inválida indo para a `guias-dlq` depois de 3 tentativas. Revisei as respostas contra a documentação do SQS (visibility timeout, filas padrão e DLQ) e sei explicar cada parte do código.

## Referências

- ElasticMQ: https://github.com/softwaremill/elasticmq
- Visibility timeout: https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/sqs-visibility-timeout.html
- Filas padrão: https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/standard-queues.html
- Filas de mensagens mortas: https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/sqs-dead-letter-queues.html
