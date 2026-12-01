#!/usr/bin/env bash
D=$(cd "$(dirname "$0")" && pwd)
T="tmux -L demo"
$T kill-server 2>/dev/null
$T -f $D/tmux.conf new-session -d -s demo -x 220 -y 50 "bash --rcfile $D/rc"
P_MQ=$($T display -p -t demo '#{pane_id}')
P_A=$($T split-window -v -l 30 -t $P_MQ -P -F '#{pane_id}' "bash --rcfile $D/rc")
P_CMD=$($T split-window -h -l 135 -t $P_MQ -P -F '#{pane_id}' "bash --rcfile $D/rc")
P_B=$($T split-window -h -l 50% -t $P_A -P -F '#{pane_id}' "bash --rcfile $D/rc")
$T select-pane -t $P_MQ -T "1. ElasticMQ (fila)"
$T select-pane -t $P_CMD -T "2. Comandos / Produtor"
$T select-pane -t $P_A -T "3. Consumidor A"
$T select-pane -t $P_B -T "4. Consumidor B"
$T select-pane -t $P_CMD

asciinema rec --headless --window-size 220x50 --overwrite -q -c "$T attach -t demo" "$D/demo.cast" &
REC=$!
sleep 2

t() { local p=$1 s=$2 i; for ((i=0;i<${#s};i++)); do $T send-keys -t $p -l -- "${s:$i:1}"; sleep 0.012; done; sleep 0.3; $T send-keys -t $p Enter; }
w() { sleep 0.6; while ! $T capture-pane -p -t $1 | grep -v '^ *$' | tail -1 | grep -q 'atividade-mensageria\$ *$'; do sleep 0.2; done; sleep 1.2; }
stop() { $T send-keys -t $1 C-c; w $1; }
EPX="--endpoint-url http://localhost:9324"
Q=http://localhost:9324/000000000000

# Cena 1: subir a fila
t $P_CMD "# Caminho A: ElasticMQ no Docker, mesma API do Amazon SQS"
t $P_MQ "docker run --rm --name elasticmq -p 9324:9324 -p 9325:9325 softwaremill/elasticmq-native"
sleep 4

# Cena 2: criar fila com visibility timeout
t $P_CMD "# 1) Criar a fila guias com visibility timeout de 15 s"
t $P_CMD "export AWS_ACCESS_KEY_ID=x AWS_SECRET_ACCESS_KEY=x AWS_DEFAULT_REGION=us-east-1"
t $P_CMD 'EP="--endpoint-url http://localhost:9324"'
t $P_CMD 'aws sqs create-queue --queue-name guias --attributes VisibilityTimeout=15 $EP'
w $P_CMD
sleep 1
t $P_CMD "aws sqs get-queue-attributes --queue-url $Q/guias --attribute-names VisibilityTimeout \$EP"
w $P_CMD
sleep 3

# Cena 3: codigo do consumidor
$T send-keys -t $P_CMD C-l
t $P_CMD "# 2) O consumidor processa e SO DEPOIS apaga (delete_message = confirmacao)"
t $P_CMD "sed -n '46,58p' consumidor.py"
w $P_CMD
sleep 7

# Cena 4: dois consumidores + produtor
$T send-keys -t $P_CMD C-l
t $P_CMD "# 3) Dois consumidores (cada um com seu PID) dividindo o trabalho"
t $P_A "python consumidor.py"
t $P_B "python consumidor.py"
sleep 2
t $P_CMD "# Produtor: 20 pedidos validos + 1 invalido (sem requisicaoId)"
t $P_CMD "python produtor.py"
w $P_CMD
sleep 6
t $P_CMD "# A invalida nao e apagada: some por 15 s (visibility timeout) e volta"
sleep 8
t $P_CMD "aws sqs get-queue-attributes --queue-url $Q/guias --attribute-names ApproximateNumberOfMessagesNotVisible \$EP"
w $P_CMD
sleep 14
stop $P_A
stop $P_B

# Cena 5: DLQ
$T send-keys -t $P_CMD C-l
$T send-keys -t $P_A C-l
$T send-keys -t $P_B C-l
t $P_CMD "# 4) Opcional: DLQ. Apos 3 recebimentos a invalida vai para guias-dlq"
t $P_CMD "./scripts/criar_filas.sh > /dev/null"
w $P_CMD
t $P_CMD "aws sqs get-queue-attributes --queue-url $Q/guias-com-dlq --attribute-names RedrivePolicy \$EP"
w $P_CMD
t $P_A "QUEUE_NAME=guias-com-dlq python consumidor.py"
sleep 2
t $P_CMD "QUEUE_NAME=guias-com-dlq python produtor.py"
sleep 50
stop $P_A
$T send-keys -t $P_CMD C-l
t $P_CMD "# A invalida saiu da fila principal e esta na DLQ:"
t $P_CMD "aws sqs get-queue-attributes --queue-url $Q/guias-com-dlq --attribute-names ApproximateNumberOfMessages \$EP"
w $P_CMD
t $P_CMD "aws sqs receive-message --queue-url $Q/guias-dlq --attribute-names ApproximateReceiveCount \$EP --query 'Messages[].{Body:Body,Recebimentos:Attributes.ApproximateReceiveCount}'"
w $P_CMD
sleep 3
t $P_CMD "# Fim: confirmacao, divisao do trabalho, reentrega apos visibility timeout e DLQ"
sleep 3

$T kill-server
wait $REC
docker rm -f elasticmq >/dev/null 2>&1
echo "gravacao concluida"
