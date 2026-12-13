#!/bin/sh
# Testes de integração do ARA 391.
set -eu
cd "$(dirname "$0")/.."
falhas=0
total=0
conferir() {
    total=$((total + 1))
    if [ "$1" = "$2" ]; then
        :
    else
        falhas=$((falhas + 1))
        echo "FALHOU: $3 (esperado [$2], obtido [$1])"
    fi
}
contem() {
    total=$((total + 1))
    case "$1" in
        *"$2"*) : ;;
        *) falhas=$((falhas + 1)); echo "FALHOU: $3 não contém [$2]" ;;
    esac
}

conferir "$(./bin/ara391 --version)" "ARA 391 1.0.0" "versão"
demo=$(./bin/ara391 demo)
contem "$demo" "psi(5000)" "demo ruína"
contem "$demo" "0.362165" "demo psi(5000)"
contem "$demo" "limite de Lundberg = 0.434598" "demo Lundberg"
contem "$demo" "e_0 = 77.01" "demo esperança de vida"
contem "$demo" "Prêmio puro anual P = benefício*A/ä = 390.36" "demo prêmio puro"
contem "$demo" "t = 10  reserva = 1669.67" "demo reserva"
contem "$demo" "VaR 99% (aprox. normal) = 146526.96" "demo VaR"
contem "$(./bin/ara391 ruina 10000)" "psi = 0.157396" "ruina 10000"
contem "$(./bin/ara391 tabua)" "Idade mediana" "tábua"
contem "$(./bin/ara391 premios)" "Prêmio comercial" "prêmios"
contem "$(./bin/ara391 reservas)" "Recursão em t=5" "reservas"
contem "$(./bin/ara391 carteira)" "E[S] = lambda*mu = 100000.00" "carteira"
contem "$(./bin/ara391 api resumo)" '"linguagem":"Ballerina"' "api resumo"
contem "$(./bin/ara391 api ruina 5000)" '"psi":0.362165' "api ruina"
contem "$(./bin/ara391 api premios)" '"premio_puro":390.36' "api prêmios"
contem "$(./bin/ara391 pagina)" "APÓLICE Nº 391" "página"
contem "$(./bin/ara391 ajuda)" "grafico" "ajuda"

# grafico.svg gerado pelo núcleo deve ser byte-idêntico ao versionado
./bin/ara391 grafico > build/grafico-teste.svg
total=$((total + 1))
if ! cmp -s build/grafico-teste.svg assets/grafico.svg; then
    falhas=$((falhas + 1)); echo "FALHOU: grafico.svg difere do gerado"
fi

# testes internos em Ballerina (72 verificações)
./bin/ara391 testes > build/testes-teste.txt
contem "$(cat build/testes-teste.txt)" "72/72" "testes Ballerina"

echo "Integração: $((total - falhas))/$total passaram"
[ "$falhas" -eq 0 ]
