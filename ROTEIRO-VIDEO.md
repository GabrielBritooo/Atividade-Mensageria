# Roteiro do vídeo (até 3 min)

Preparar antes de gravar: 4 terminais lado a lado na pasta do projeto, com `source .venv/bin/activate` já rodado. Terminal 1 = ElasticMQ, 2 = consumidor A, 3 = consumidor B, 4 = comandos.

| Tempo | O que mostrar | O que falar |
|---|---|---|
| 0:00 a 0:20 | T1: `docker run --rm -p 9324:9324 -p 9325:9325 softwaremill/elasticmq-native` | "Caminho A: ElasticMQ, compatível com a API do SQS, rodando em Docker." |
| 0:20 a 0:40 | T4: `./scripts/criar_filas.sh` | "Criei a fila guias com visibility timeout de 15 segundos, e uma fila com DLQ." |
| 0:40 a 1:00 | Mostrar rápido `consumidor.py` | "O consumidor processa e só depois chama delete_message. Se falhar, não apaga." |
| 1:00 a 1:50 | T2 e T3: `python consumidor.py` em cada. T4: `python produtor.py` | "Dois consumidores, cada um com seu PID. O produtor manda 20 válidas e 1 inválida. Vejam: 10 para cada um, intercaladas." |
| 1:50 a 2:30 | Esperar e mostrar a inválida voltando | "A inválida volta a cada 15 segundos, às vezes em um consumidor, às vezes no outro, e o ApproximateReceiveCount sobe." |
| 2:30 a 3:00 | Ctrl+C nos dois. Opcional: abrir http://localhost:9325 | "Sem DLQ ela voltaria para sempre. Com maxReceiveCount 3 ela vai para a guias-dlq." |

Antes de gravar, se a fila tiver sobra de testes anteriores:

```bash
aws sqs purge-queue --queue-url http://localhost:9324/000000000000/guias --endpoint-url http://localhost:9324
```
