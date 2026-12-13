# ARA 391 — Teoria atuarial em Ballerina

![logo](assets/logo.svg)

**O risco, sob carimbo**

![demo](assets/demo.gif)

Uma apólice de seguro antiga, impressa em papel amarelado, com selos
e carimbos — e, cláusula por cláusula, a matemática que sustenta a
promessa: a ruína de Cramér-Lundberg e o coeficiente de ajuste, a
tábua de mortalidade, os prêmios pelo princípio da equivalência, as
reservas prospectivas e a carteira em Poisson composto. Todo o
núcleo matemático é escrito em **Ballerina**, a linguagem de
integração da WSO2 — aqui ela assina a apólice inteira, do cálculo
da ruína ao carimbo final.

![print](assets/print.png)

![gráfico](assets/grafico.svg)

## Perguntas e respostas

| Pergunta | Resposta |
|---|---|
| λ=2 sinistros/ano, sinistro médio 1000, θ=20%: taxa de prêmio c? | c=(1+θ)λμ = **2400,00**/ano |
| Coeficiente de ajuste R (sinistros exponenciais)? | R=θ/((1+θ)μ) = **0,000166667** |
| E com sinistros gama (k=2, mesma média, metade da variância)? | R = **0,000226765** — menos variância, ajuste maior |
| Probabilidade de ruína com capital inicial u=5000? | ψ(5000) = **0,362165** |
| Limite de Lundberg em u=5000? | exp(−R·5000) = **0,434598** |
| ψ(0)? E ψ(10000)? | **0,833333** e **0,157396** |
| Simulação de 5.000 trajetórias em u=5000? | **0,372800**, perto dos 0,362165 analíticos |
| Tábua Gompertz-Makeham: q₄₀, q₆₀, q₉₀? | **0,001923**, **0,010033**, **0,154421** |
| Esperança de vida e₀ e e₆₅? Idade mediana? | **77,01** e **17,53** anos; mediana **81** anos |
| Temporário 40 anos/20 anos, benefício 100000, juros 4%: prêmio puro? | **390,36**/ano (comercial: **600,40**) |
| Vida inteira aos 40? | prêmio puro **1240,13**/ano |
| Reserva prospectiva em t=5, t=10, t=20? | **1001,87**, **1669,67** e **0,00** |
| Carteira λ=50, μ=2000: E[S], desvio, VaR 99%? | **100000,00**, **20000,00**, **146526,96** |

## Como rodar

Requer o **Ballerina 2201.10.0** (distribuição oficial de
ballerina.io) e um **JDK 17**. O lançador procura o Ballerina nesta
ordem: `$BAL_BIN`, `~/ballerina-ara391/bin/bal`, `./ballerina/bin/bal`
e `bal` no PATH; o JDK em `$JAVA_HOME`, `~/jdk-17` ou no PATH. Na
primeira execução ele compila `src/ara391.bal` para
`build/ara391.jar` (cerca de um minuto); depois roda o jar direto.

```sh
chmod +x bin/ara391
./bin/ara391 --version
./bin/ara391 demo
./bin/ara391 ruina 10000
make test
make serve   # http://127.0.0.1:3910
```

Saída real de `./bin/ara391 ruina 5000` (trecho):

```text
CLÁUSULA 1 — Ruína de Cramér-Lundberg
Processo de excedente U(t) = u + c*t - soma dos sinistros
lambda = 2.0 sinistros/ano, sinistro exponencial médio 1000.00, theta = 0.20
Prêmio esperado anual: 2000.00  taxa de prêmio c = (1+theta)*lambda*mu = 2400.00
Coeficiente de ajuste R = theta/((1+theta)*mu) = 0.000166667
R (sinistros gama k=2, mesma média) = 0.000226765  (menos variância, ajuste maior)
psi(u) = 1/(1+theta) * exp(-R*u);  limite de Lundberg: exp(-R*u)
u = 0  psi(u) = 0.833333  Lundberg = 1.000000
u = 5000  psi(u) = 0.362165  Lundberg = 0.434598
u = 10000  psi(u) = 0.157396  Lundberg = 0.188876
Simulação (5000 trajetórias, semente 391) em u = 5000: 0.372800 contra psi(5000) = 0.362165
```

Saída real de `./bin/ara391 premios`:

```text
CLÁUSULA 3 — Prêmios pelo princípio da equivalência
Seguro temporário: idade 40, prazo 20 anos, benefício 100000.00, juros de 4% ao ano
A^1_{40:20} = 0.053770  (prêmio único puro = 5377.00)
Anuidade ä_{40:20} = 13.774483
Prêmio puro anual P = benefício*A/ä = 390.36
Prêmio comercial (despesas 150/ano + 10% do bruto) = 600.40
Vida inteira: A_40 = 0.243818  ä_40 = 19.660723  P = 1240.13
Dotal puro de 20 anos (v^20 * l_60/l_40) = 0.416442
Identidade: A_40 = 1 - d*ä_40, com d = i/(1+i) = 0.038462.
```

## Comandos

| Comando | O que faz |
|---|---|
| `--version` | `ARA 391 1.0.0` |
| `demo` | demonstração determinística completa (74 linhas) |
| `ruina [u]` | Cramér-Lundberg: ψ(u), ajuste, Lundberg, simulação |
| `tabua` | tábua Gompertz-Makeham: q_x, l_x, d_x, e_x |
| `premios` | prêmio puro e comercial, vida inteira, dotal puro |
| `reservas` | reservas prospectivas e a recursão conferida |
| `carteira` | Poisson composto: média, desvio, VaR, cauda |
| `grafico` | SVG de ψ(u) e do limite de Lundberg (stdout) |
| `pagina` | página HTML da apólice (stdout) |
| `api <rota> [u]` | JSON: `resumo`, `ruina`, `tabua`, `premios`, `reservas`, `carteira` |
| `testes` | 72 verificações internas em Ballerina |
| `ajuda` | ajuda |

## Web e API

`make serve` sobe um despachante Python mínimo em **127.0.0.1:3910**
(o núcleo é todo Ballerina; o despachante só repassa rotas, porque o
programa de linha de comando em arquivo único não expõe servidor
HTTP). A página é a apólice impressa: papel amarelado, borda dupla,
serifada, selos e carimbo — sem gradiente, sem vidro, sem brilho.

- `GET /` — página da apólice
- `GET /api/resumo`, `/api/tabua`, `/api/premios`, `/api/reservas`,
  `/api/carteira` — JSON
- `GET /api/ruina?u=5000` — JSON (`u` de 0 a 100000; fora disso, 400)
- rota desconhecida: 404; método diferente de GET: 405

Exemplo real de `GET /api/ruina?u=5000`:

```json
{"u":5000.00,"psi":0.362165,"limite_lundberg":0.434598,"coef_ajuste":0.000166667,"coef_ajuste_gama":0.000226765,"taxa_premio":2400.00}
```

## A matemática, cláusula por cláusula

**Cláusula 1 — ruína.** O excedente é U(t) = u + c·t − Σ sinistros,
com chegadas de Poisson (λ=2/ano), sinistros exponenciais de média
1000 e prêmio c = (1+θ)λμ = 2400 com carregamento θ=20%. O
coeficiente de ajuste R resolve λ(M_X(R)−1) = cR; no caso
exponencial, R = θ/((1+θ)μ) = 0,000166667 e a ruína é exata:
ψ(u) = (1/(1+θ))·exp(−R·u). Daí ψ(5000) = 0,362165, sempre abaixo
do limite de Lundberg exp(−R·u) = 0,434598. Com sinistros gama
(k=2, mesma média, metade da variância), a equação de Lundberg é
resolvida por bisseção e R sobe para 0,000226765: risco menos
disperso, ruína que decai mais rápido. A simulação determinística
(LCG próprio, semente 391, 5.000 trajetórias de até 1.000 sinistros)
dá 0,372800 em u=5000, a um desvio-padrão de Monte Carlo do valor
analítico. Cada 1000 de capital inicial multiplica a ruína por
exp(−1000R) = 0,846482.

**Cláusula 2 — mortalidade.** A tábua é o modelo de
Gompertz-Makeham: força de mortalidade μ_x = A + B·c^x com
A=0,0005, B=0,00003, c=1,10, integrada ano a ano para obter q_x e
l_x a partir de uma coorte de 100.000. Resultam q₄₀=0,001923,
q₆₀=0,010033, q₉₀=0,154421, esperança de vida e₀=77,01 anos,
e₆₅=17,53 e idade mediana 81. É uma tábua-modelo de estudo, não uma
tábua oficial de seguradora ou de órgão regulador.

**Cláusula 3 — prêmios.** Pelo princípio da equivalência, o prêmio
puro anual iguala o valor presente esperado dos benefícios ao da
anuidade: P = benefício·A¹₄₀:₂₀/ä₄₀:₂₀, com juros técnicos de 4%.
A¹₄₀:₂₀=0,053770 e ä₄₀:₂₀=13,774483 dão P=390,36/ano para benefício
de 100.000; somando despesas fixas de 150/ano e 10% do prêmio bruto,
o comercial é 600,40. Na vida inteira, A₄₀=0,243818 e
ä₄₀=19,660723 dão 1240,13/ano, e a identidade clássica
A_x = 1 − d·ä_x (d=i/(1+i)) confere ao centavo. O dotal puro de 20
anos vale v²⁰·l₆₀/l₄₀ = 0,416442 por unidade.

**Cláusula 4 — reservas.** A reserva prospectiva no aniversário t é
o que falta guardar hoje: ₜV = benefício·A¹₄₀₊ₜ:₂₀₋ₜ −
P·ä₄₀₊ₜ:₂₀₋ₜ. Ela nasce zero (equivalência), sobe a 1001,87 em t=5
e 1669,67 em t=10, e volta a zero no fim do prazo. A recursão
(V+P)(1+i) = q·benefício + p·V′ é conferida numericamente em t=5 e
t=10: os dois lados dão 1447,92 em t=5.

**Cláusula 5 — carteira.** Com λ=50 sinistros/ano de média 2000, o
agregado S (Poisson composto) tem E[S]=100.000, Var(S)=λ·E[X²] e
desvio 20.000 — coeficiente de variação de 0,20, bem menor que o do
risco individual: é a lei dos grandes números trabalhando pela
seguradora. Pela aproximação normal, o VaR 99% é 146.526,96 e
P(S>150.000) ≈ 0,006210.

## Testes

```sh
make test
```

72 verificações internas em Ballerina (âncoras analíticas de ruína,
tábua, prêmios, reservas e carteira, conferidas independentemente
em Python; simulações com semente fixa; recursão da reserva;
identidade A_x = 1 − d·ä_x) e testes de integração em shell,
incluindo o `grafico.svg` byte-idêntico ao gerado pelo núcleo.

## Estrutura

```text
bin/ara391            lançador (localiza Ballerina e JDK 17, compila o jar)
src/ara391.bal        núcleo completo em Ballerina
src/web.py            despachante web mínimo (127.0.0.1:3910)
tests/testes.sh       integração
tools/make_gifs.py    gera demo.gif e print.png (PIL)
assets/               logo.svg, grafico.svg, demo.gif, print.png
```

## Ressalvas honestas

- A tábua Gompertz-Makeham é um modelo de estudo com parâmetros
  ilustrativos; precificação real usa tábuas oficiais (ex.: BR-EMS),
  seleção de risco, lapsos, impostos e capital regulatório.
- ψ(u) exata vale para sinistros exponenciais; para a gama só o
  coeficiente de ajuste é calculado (bisseção) — a ruína exata
  exigiria inverter a transformada ou resolver a equação integral.
- A simulação corta em 1.000 sinistros por trajetória (≈500 anos);
  ruínas depois disso são raras, mas o estimador é levemente
  otimista, e o erro de Monte Carlo com 5.000 trajetórias é de
  cerca de ±0,007.
- O VaR da carteira usa a aproximação normal; a distribuição real
  do Poisson composto é assimétrica à direita, então a cauda
  verdadeira é um pouco mais pesada (Panjer ou FFT dariam o valor
  exato da discretização).
- A primeira execução compila o jar do Ballerina (cerca de um
  minuto) e cada comando sobe a JVM; não é uma ferramenta de
  milissegundos, é uma apólice que se lê com calma.
- Valores de estudo: nada aqui é oferta de seguro nem recomendação
  atuarial para um caso concreto.

## Licença

MIT © 2026 allyxzs. Veja [LICENSE](LICENSE).
