// ARA 391 — Teoria atuarial em Ballerina.
// Apólice antiga, selos e carimbos: ruína de Cramér-Lundberg,
// coeficiente de ajuste, tábua de mortalidade Gompertz-Makeham,
// prêmios pelo princípio da equivalência e reservas prospectivas.
// Todo o núcleo matemático vive neste arquivo Ballerina; o
// despachante Python (src/web.py) só repassa rotas HTTP.

import ballerina/io;
import ballerina/lang.'float as fl;
import ballerina/lang.'int as intt;

// ---------- parâmetros da apólice-modelo ----------
const float LAMBDA = 2.0;        // sinistros por ano (Poisson)
const float MU = 1000.0;         // sinistro médio (exponencial), em reais
const float THETA = 0.2;         // carregamento de segurança
const float JUROS = 0.04;        // taxa técnica anual
const float BENEFICIO = 100000.0;
const int IDADE = 40;
const int PRAZO = 20;

// ---------- utilidades de formatação ----------
function fmt(float x, int casas) returns string {
    boolean negativo = x < 0.0;
    float ax = negativo ? -x : x;
    float escala = fl:pow(10.0, <float>casas);
    int escalado = <int>fl:floor(ax * escala + 0.5);
    int base = <int>escala;
    int inteiro = escalado / base;
    int fracao = escalado % base;
    string sinal = (negativo && escalado != 0) ? "-" : "";
    if casas == 0 {
        return sinal + inteiro.toString();
    }
    string frac = fracao.toString();
    while frac.length() < casas {
        frac = "0" + frac;
    }
    return sinal + inteiro.toString() + "." + frac;
}

function f2(float x) returns string { return fmt(x, 2); }
function f4(float x) returns string { return fmt(x, 4); }
function f6(float x) returns string { return fmt(x, 6); }
function f1(float x) returns string { return fmt(x, 1); }

function aprox(float a, float b, float tol) returns boolean {
    return fl:abs(a - b) <= tol;
}

// ---------- gerador determinístico (LCG) ----------
int estadoLcg = 391;

function uniforme() returns float {
    estadoLcg = (1103515245 * estadoLcg + 12345) % 2147483648;
    return (<float>estadoLcg + 0.5) / 2147483648.0;
}

// ---------- Cramér-Lundberg ----------
function taxaPremio() returns float {
    return (1.0 + THETA) * LAMBDA * MU;
}

// Coeficiente de ajuste, sinistros exponenciais: R = theta/((1+theta)*mu).
function coefAjuste() returns float {
    return THETA / ((1.0 + THETA) * MU);
}

// Probabilidade de ruína exata, sinistros exponenciais.
function psi(float u) returns float {
    return (1.0 / (1.0 + THETA)) * fl:exp(-coefAjuste() * u);
}

function psiTheta(float u, float theta) returns float {
    float r = theta / ((1.0 + theta) * MU);
    return (1.0 / (1.0 + theta)) * fl:exp(-r * u);
}

// Limite de Lundberg: psi(u) <= exp(-R u).
function limiteLundberg(float u) returns float {
    return fl:exp(-coefAjuste() * u);
}

// Equação de Lundberg para sinistros gama(k=2, escala=500), mesma
// média 1000 e metade da variância: lambda*(M(R)-1) = c*R,
// M(t) = (1-500t)^-2. Resolve por bisseção.
function coefAjusteGama() returns float {
    float lo = 0.000000001;
    float hi = 0.0019;
    foreach int _ in 0 ..< 200 {
        float mid = (lo + hi) / 2.0;
        float m = fl:pow(1.0 - 500.0 * mid, -2.0);
        float f = LAMBDA * (m - 1.0) - taxaPremio() * mid;
        if f < 0.0 {
            lo = mid;
        } else {
            hi = mid;
        }
    }
    return (lo + hi) / 2.0;
}

// Simulação determinística do processo de excedente U(t):
// 5000 trajetórias, até 1000 sinistros cada, semente 391.
function simRuina(float u) returns float {
    estadoLcg = 391;
    int ruinas = 0;
    int trajetorias = 5000;
    foreach int _ in 0 ..< trajetorias {
        float excedente = u;
        boolean caiu = false;
        int eventos = 0;
        while eventos < 1000 && !caiu {
            float dt = -fl:log(1.0 - uniforme()) / LAMBDA;
            excedente += taxaPremio() * dt;
            float sinistro = -MU * fl:log(1.0 - uniforme());
            excedente -= sinistro;
            if excedente < 0.0 {
                caiu = true;
            }
            eventos += 1;
        }
        if caiu {
            ruinas += 1;
        }
    }
    return <float>ruinas / <float>trajetorias;
}

// ---------- tábua de mortalidade Gompertz-Makeham ----------
// Força de mortalidade mu_x = A + B*c^x (tábua-modelo, não oficial).
const float GM_A = 0.0005;
const float GM_B = 0.00003;
const float GM_C = 1.10;

function qx(int x) returns float {
    float integral = GM_A + GM_B * fl:pow(GM_C, <float>x)
        * (GM_C - 1.0) / fl:log(GM_C);
    return 1.0 - fl:exp(-integral);
}

// l_x para x = 0..121, radix 100000.
function tabuaL() returns float[] {
    float[] l = [100000.0];
    foreach int x in 0 ..< 121 {
        l.push(l[x] * (1.0 - qx(x)));
    }
    return l;
}

function esperancaVida(int x) returns float {
    float[] l = tabuaL();
    float soma = 0.0;
    foreach int k in 1 ..< (121 - x) {
        soma += l[x + k] / l[x];
    }
    return soma + 0.5;
}

function idadeMediana() returns int {
    float[] l = tabuaL();
    foreach int x in 0 ..< 122 {
        if l[x] <= 50000.0 {
            return x;
        }
    }
    return 121;
}

// ---------- prêmios e reservas ----------
function desconto() returns float {
    return 1.0 / (1.0 + JUROS);
}

// Seguro temporário: A^1_{x:n} (benefício unitário no fim do ano da morte).
function aTemporario(int x, int n) returns float {
    float[] l = tabuaL();
    float v = desconto();
    float soma = 0.0;
    foreach int k in 0 ..< n {
        soma += fl:pow(v, <float>(k + 1)) * (l[x + k] / l[x]) * qx(x + k);
    }
    return soma;
}

// Anuidade antecipada temporária ä_{x:n}.
function anuidade(int x, int n) returns float {
    float[] l = tabuaL();
    float v = desconto();
    float soma = 0.0;
    foreach int k in 0 ..< n {
        soma += fl:pow(v, <float>k) * (l[x + k] / l[x]);
    }
    return soma;
}

function aVidaInteira(int x) returns float {
    return aTemporario(x, 120 - x);
}

function anuidadeVidaInteira(int x) returns float {
    return anuidade(x, 120 - x);
}

// Prêmio puro anual pelo princípio da equivalência.
function premioPuro() returns float {
    return BENEFICIO * aTemporario(IDADE, PRAZO) / anuidade(IDADE, PRAZO);
}

function premioVidaInteira() returns float {
    return BENEFICIO * aVidaInteira(IDADE) / anuidadeVidaInteira(IDADE);
}

// Prêmio comercial: despesas fixas de 150/ano e 10% do prêmio bruto.
function premioBruto() returns float {
    return (premioPuro() + 150.0) / 0.9;
}

// Reserva prospectiva no aniversário t da apólice temporária.
function reserva(int t) returns float {
    if t >= PRAZO {
        return 0.0;
    }
    return BENEFICIO * aTemporario(IDADE + t, PRAZO - t)
        - premioPuro() * anuidade(IDADE + t, PRAZO - t);
}

// ---------- carteira: Poisson composto ----------
const float CART_LAMBDA = 50.0;
const float CART_MU = 2000.0;

function carteiraMedia() returns float {
    return CART_LAMBDA * CART_MU;
}

function carteiraDesvio() returns float {
    // Var(S) = lambda * E[X^2] = lambda * 2*mu^2 (exponencial).
    return fl:sqrt(CART_LAMBDA * 2.0 * CART_MU * CART_MU);
}

// Phi(z) normal padrão, aproximação de Abramowitz-Stegun via erf.
function phiNormal(float z) returns float {
    float x = z / fl:sqrt(2.0);
    float sinal = x < 0.0 ? -1.0 : 1.0;
    float ax = fl:abs(x);
    float t = 1.0 / (1.0 + 0.3275911 * ax);
    float y = 1.0 - (((((1.061405429 * t - 1.453152027) * t)
        + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t
        * fl:exp(-ax * ax);
    float erf = sinal * y;
    return 0.5 * (1.0 + erf);
}

function carteiraVar99() returns float {
    return carteiraMedia() + 2.326348 * carteiraDesvio();
}

function carteiraProbAcima(float limite) returns float {
    float z = (limite - carteiraMedia()) / carteiraDesvio();
    return 1.0 - phiNormal(z);
}

// ---------- comandos de texto ----------
function cmdRuina(float u) returns string {
    string s = "CLÁUSULA 1 — Ruína de Cramér-Lundberg\n";
    s += "Processo de excedente U(t) = u + c*t - soma dos sinistros\n";
    s += "lambda = " + f1(LAMBDA) + " sinistros/ano, sinistro exponencial médio "
        + f2(MU) + ", theta = " + f2(THETA) + "\n";
    s += "Prêmio esperado anual: " + f2(LAMBDA * MU)
        + "  taxa de prêmio c = (1+theta)*lambda*mu = " + f2(taxaPremio()) + "\n";
    s += "Coeficiente de ajuste R = theta/((1+theta)*mu) = " + fmt(coefAjuste(), 9) + "\n";
    s += "R (sinistros gama k=2, mesma média) = " + fmt(coefAjusteGama(), 9)
        + "  (menos variância, ajuste maior)\n";
    s += "psi(u) = 1/(1+theta) * exp(-R*u);  limite de Lundberg: exp(-R*u)\n";
    float[] us = [0.0, 1000.0, 2500.0, 5000.0, 10000.0, 15000.0, 20000.0];
    foreach float uu in us {
        s += "u = " + fmt(uu, 0) + "  psi(u) = " + f6(psi(uu))
            + "  Lundberg = " + f6(limiteLundberg(uu)) + "\n";
    }
    s += "Para u = " + f2(u) + ": psi = " + f6(psi(u))
        + ", limite de Lundberg = " + f6(limiteLundberg(u)) + "\n";
    s += "Simulação (5000 trajetórias, semente 391) em u = 5000: "
        + f6(simRuina(5000.0)) + " contra psi(5000) = " + f6(psi(5000.0)) + "\n";
    s += "Capital inicial compra segurança exponencial: cada 1000 a mais\n";
    s += "multiplica a ruína por exp(-1000*R) = " + f6(fl:exp(-1000.0 * coefAjuste())) + ".";
    return s;
}

function cmdTabua() returns string {
    float[] l = tabuaL();
    string s = "CLÁUSULA 2 — Tábua de mortalidade (Gompertz-Makeham)\n";
    s += "Força de mortalidade mu_x = A + B*c^x, A = 0.0005, B = 0.00003, c = 1.10\n";
    s += "Tábua-modelo para estudo; não é tábua oficial de seguradora.\n";
    s += "idade   q_x        l_x        d_x\n";
    int[] idades = [0, 20, 30, 40, 50, 60, 65, 70, 80, 90, 100];
    foreach int x in idades {
        s += fmt(<float>x, 0) + "      " + f6(qx(x)) + "   "
            + f2(l[x]) + "   " + f2(l[x] * qx(x)) + "\n";
    }
    s += "Esperança de vida: e_0 = " + f2(esperancaVida(0))
        + "  e_40 = " + f2(esperancaVida(40))
        + "  e_65 = " + f2(esperancaVida(65)) + "\n";
    s += "Idade mediana da coorte (l_x <= 50000): " + idadeMediana().toString() + " anos\n";
    s += "Sobrevivência dos 40 aos 65: l_65/l_40 = " + f6(l[65] / l[40]) + ".";
    return s;
}

function cmdPremios() returns string {
    float a1 = aTemporario(IDADE, PRAZO);
    float an = anuidade(IDADE, PRAZO);
    string s = "CLÁUSULA 3 — Prêmios pelo princípio da equivalência\n";
    s += "Seguro temporário: idade 40, prazo 20 anos, benefício "
        + f2(BENEFICIO) + ", juros de 4% ao ano\n";
    s += "A^1_{40:20} = " + f6(a1) + "  (prêmio único puro = "
        + f2(BENEFICIO * a1) + ")\n";
    s += "Anuidade ä_{40:20} = " + f6(an) + "\n";
    s += "Prêmio puro anual P = benefício*A/ä = " + f2(premioPuro()) + "\n";
    s += "Prêmio comercial (despesas 150/ano + 10% do bruto) = "
        + f2(premioBruto()) + "\n";
    s += "Vida inteira: A_40 = " + f6(aVidaInteira(IDADE))
        + "  ä_40 = " + f6(anuidadeVidaInteira(IDADE))
        + "  P = " + f2(premioVidaInteira()) + "\n";
    float[] l = tabuaL();
    float dotal = fl:pow(desconto(), 20.0) * l[60] / l[40];
    s += "Dotal puro de 20 anos (v^20 * l_60/l_40) = " + f6(dotal) + "\n";
    s += "Identidade: A_40 = 1 - d*ä_40, com d = i/(1+i) = "
        + f6(JUROS / (1.0 + JUROS)) + ".";
    return s;
}

function cmdReservas() returns string {
    string s = "CLÁUSULA 4 — Reservas prospectivas da apólice temporária\n";
    s += "tV = benefício*A^1_{40+t:20-t} - P*ä_{40+t:20-t}, P = "
        + f2(premioPuro()) + "\n";
    int[] ts = [0, 1, 5, 10, 15, 19, 20];
    foreach int t in ts {
        s += "t = " + t.toString() + "  reserva = " + f2(reserva(t)) + "\n";
    }
    int t = 5;
    float lhs = (reserva(t) + premioPuro()) * (1.0 + JUROS);
    float rhs = qx(IDADE + t) * BENEFICIO
        + (1.0 - qx(IDADE + t)) * reserva(t + 1);
    s += "Recursão em t=5: (V+P)*(1+i) = " + f2(lhs)
        + "  q*B + p*V' = " + f2(rhs) + "\n";
    s += "A reserva nasce zero, engorda no meio do prazo e morre zero:\n";
    s += "é o dinheiro guardado hoje para as promessas de amanhã.";
    return s;
}

function cmdCarteira() returns string {
    string s = "CLÁUSULA 5 — Carteira: sinistros agregados (Poisson composto)\n";
    s += "lambda = " + f1(CART_LAMBDA) + " sinistros/ano, sinistro médio "
        + f2(CART_MU) + "\n";
    s += "E[S] = lambda*mu = " + f2(carteiraMedia()) + "\n";
    s += "Var(S) = lambda*E[X^2] = " + fmt(CART_LAMBDA * 2.0 * CART_MU * CART_MU, 0)
        + "  desvio = " + f2(carteiraDesvio()) + "\n";
    s += "Coeficiente de variação = " + f4(carteiraDesvio() / carteiraMedia()) + "\n";
    s += "Prêmio com theta = 0.20: " + f2(1.2 * carteiraMedia()) + "\n";
    s += "VaR 99% (aprox. normal) = " + f2(carteiraVar99())
        + "  margem sobre a média = " + f2(carteiraVar99() - carteiraMedia()) + "\n";
    s += "P(S > 150000) aprox. normal = " + f6(carteiraProbAcima(150000.0)) + "\n";
    s += "A lei dos grandes números encolhe o risco relativo da carteira.";
    return s;
}

function cmdDemo() returns string {
    string s = "ARA 391 — Teoria atuarial em Ballerina\n";
    s += "O risco, sob carimbo\n";
    s += "Apólice-modelo nº 391: ruína, mortalidade, prêmios e reservas.\n\n";
    s += cmdRuina(5000.0) + "\n\n";
    s += cmdTabua() + "\n\n";
    s += cmdPremios() + "\n\n";
    s += cmdReservas() + "\n\n";
    s += cmdCarteira();
    return s;
}

function cmdAjuda() returns string {
    return "ARA 391 — Teoria atuarial em Ballerina\n"
        + "Uso: ara391 <comando> [argumento]\n"
        + "  --version   ARA 391 1.0.0\n"
        + "  demo        demonstração determinística completa\n"
        + "  ruina [u]   Cramér-Lundberg: psi(u), ajuste, simulação\n"
        + "  tabua       tábua Gompertz-Makeham, q_x, l_x, e_x\n"
        + "  premios     prêmio puro e comercial, vida inteira, dotal\n"
        + "  reservas    reservas prospectivas e recursão\n"
        + "  carteira    Poisson composto, VaR, probabilidade de cauda\n"
        + "  grafico     SVG de psi(u) e do limite de Lundberg (stdout)\n"
        + "  pagina      página HTML da apólice (stdout)\n"
        + "  api <rota> [u]  JSON: resumo, ruina, tabua, premios, reservas, carteira\n"
        + "  testes      verificações internas em Ballerina\n"
        + "  ajuda       esta ajuda";
}

// ---------- gráfico SVG ----------
function cmdGrafico() returns string {
    // Área de desenho: x 90..770 (u 0..20000), y 90..390 (psi 1..0).
    string curva = "";
    string limite = "";
    foreach int k in 0 ..< 41 {
        float u = <float>k * 500.0;
        float px = 90.0 + u / 20000.0 * 680.0;
        float pyPsi = 390.0 - psi(u) * 300.0;
        float pyLim = 390.0 - limiteLundberg(u) * 300.0;
        string sep = k == 0 ? "M" : "L";
        curva += sep + f1(px) + "," + f1(pyPsi) + " ";
        limite += sep + f1(px) + "," + f1(pyLim) + " ";
    }
    string s = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>"
        + "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"820\" height=\"460\" viewBox=\"0 0 820 460\">";
    s += "<rect width=\"820\" height=\"460\" fill=\"#f3e9cf\"/>";
    s += "<rect x=\"16\" y=\"16\" width=\"788\" height=\"428\" fill=\"none\" stroke=\"#6b4f2a\" stroke-width=\"2\"/>";
    s += "<rect x=\"24\" y=\"24\" width=\"772\" height=\"412\" fill=\"none\" stroke=\"#a98d5f\" stroke-width=\"1\"/>";
    s += "<text x=\"410\" y=\"58\" text-anchor=\"middle\" font-family=\"Georgia,serif\" font-size=\"25\" fill=\"#43301a\">Probabilidade de ruína psi(u)</text>";
    s += "<text x=\"410\" y=\"82\" text-anchor=\"middle\" font-family=\"Georgia,serif\" font-size=\"14\" fill=\"#6b5636\">Cramér-Lundberg, lambda=2, mu=1000, theta=0,20 · tracejado: limite de Lundberg</text>";
    // grade horizontal
    foreach int g in 0 ..< 6 {
        float valor = <float>g * 0.2;
        float py = 390.0 - valor * 300.0;
        s += "<line x1=\"90\" y1=\"" + f1(py) + "\" x2=\"770\" y2=\"" + f1(py)
            + "\" stroke=\"#cbb489\" stroke-width=\"1\"/>";
        s += "<text x=\"82\" y=\"" + f1(py + 4.0) + "\" text-anchor=\"end\" font-family=\"Georgia,serif\" font-size=\"12\" fill=\"#6b5636\">"
            + fmt(valor, 1) + "</text>";
    }
    foreach int g in 0 ..< 5 {
        float u = <float>g * 5000.0;
        float px = 90.0 + u / 20000.0 * 680.0;
        s += "<text x=\"" + f1(px) + "\" y=\"412\" text-anchor=\"middle\" font-family=\"Georgia,serif\" font-size=\"12\" fill=\"#6b5636\">"
            + fmt(u, 0) + "</text>";
    }
    s += "<line x1=\"90\" y1=\"390\" x2=\"770\" y2=\"390\" stroke=\"#6b4f2a\" stroke-width=\"1.5\"/>";
    s += "<line x1=\"90\" y1=\"90\" x2=\"90\" y2=\"390\" stroke=\"#6b4f2a\" stroke-width=\"1.5\"/>";
    s += "<path d=\"" + limite + "\" fill=\"none\" stroke=\"#2e4a62\" stroke-width=\"2\" stroke-dasharray=\"7 5\"/>";
    s += "<path d=\"" + curva + "\" fill=\"none\" stroke=\"#8c2f26\" stroke-width=\"2.5\"/>";
    // ponto psi(5000)
    float px5 = 90.0 + 5000.0 / 20000.0 * 680.0;
    float py5 = 390.0 - psi(5000.0) * 300.0;
    s += "<circle cx=\"" + f1(px5) + "\" cy=\"" + f1(py5) + "\" r=\"5\" fill=\"#8c2f26\"/>";
    s += "<text x=\"" + f1(px5 + 12.0) + "\" y=\"" + f1(py5 - 8.0)
        + "\" font-family=\"Georgia,serif\" font-size=\"14\" fill=\"#8c2f26\">psi(5000) = 0,362165</text>";
    s += "<text x=\"430\" y=\"432\" text-anchor=\"middle\" font-family=\"Georgia,serif\" font-size=\"13\" fill=\"#6b5636\">capital inicial u (reais)</text>";
    // carimbo
    s += "<g transform=\"rotate(-12 690 120)\"><rect x=\"612\" y=\"98\" width=\"156\" height=\"44\" fill=\"none\" stroke=\"#8c2f26\" stroke-width=\"2\"/>"
        + "<text x=\"690\" y=\"126\" text-anchor=\"middle\" font-family=\"Georgia,serif\" font-size=\"16\" letter-spacing=\"2\" fill=\"#8c2f26\">APÓLICE 391</text></g>";
    s += "</svg>";
    return s;
}

// ---------- página HTML ----------
function cmdPagina() returns string {
    float[] l = tabuaL();
    string linhas = "";
    int[] idades = [30, 40, 60, 65, 80, 90];
    foreach int x in idades {
        linhas += "<tr><td>" + x.toString() + "</td><td>" + f6(qx(x))
            + "</td><td>" + f2(l[x]) + "</td></tr>";
    }
    string s = "<!DOCTYPE html>\n<html lang=\"pt-BR\"><head><meta charset=\"utf-8\">"
        + "<title>ARA 391 — Apólice de teoria atuarial</title><style>"
        + "body{background:#e8dcc0;margin:0;padding:28px;font-family:Georgia,'Times New Roman',serif;color:#43301a}"
        + ".apolice{max-width:780px;margin:0 auto;background:#f6eed6;border:3px double #6b4f2a;padding:34px 42px;position:relative}"
        + "h1{font-size:30px;text-align:center;margin:4px 0;letter-spacing:1px}"
        + ".slogan{text-align:center;font-style:italic;color:#6b5636;margin:2px 0 14px}"
        + ".cab{text-align:center;letter-spacing:4px;font-size:13px;color:#8c2f26}"
        + "hr{border:none;border-top:1px solid #a98d5f;margin:16px 0}"
        + "h2{font-size:19px;color:#6b4f2a;border-bottom:1px solid #c9b489;padding-bottom:4px}"
        + "table{border-collapse:collapse;margin:10px auto;font-size:15px}"
        + "td,th{border:1px solid #a98d5f;padding:5px 14px;text-align:right}"
        + "th{background:#efe3c2}"
        + ".carimbo{position:absolute;top:96px;right:34px;transform:rotate(-12deg);border:2px solid #8c2f26;color:#8c2f26;padding:6px 14px;letter-spacing:2px;font-size:15px;background:transparent}"
        + ".selo{display:inline-block;width:74px;height:74px;border:2px dashed #2e4a62;border-radius:50%;color:#2e4a62;text-align:center;font-size:11px;line-height:1.25;padding-top:16px;box-sizing:border-box;vertical-align:middle;margin-right:14px}"
        + ".assinatura{margin-top:26px;font-style:italic}"
        + ".rodape{font-size:13px;color:#6b5636;text-align:center;margin-top:20px}"
        + "</style></head><body><div class=\"apolice\">";
    s += "<div class=\"cab\">COMPANHIA DE SEGUROS ARA · FUNDADA PARA ESTUDAR O RISCO</div>";
    s += "<h1>ARA 391 — Teoria atuarial</h1>";
    s += "<p class=\"slogan\">O risco, sob carimbo</p>";
    s += "<div class=\"carimbo\">APÓLICE Nº 391</div>";
    s += "<hr>";
    s += "<p>Segurado: quem estuda. Objeto: o processo de excedente, a mortalidade, "
        + "os prêmios e as reservas. Núcleo matemático em <b>Ballerina</b>, "
        + "cláusula por cláusula, sem letra miúda escondida.</p>";
    s += "<h2>Cláusula 1 — Ruína de Cramér-Lundberg</h2>";
    s += "<p>lambda = 2 sinistros/ano, sinistro médio 1000, theta = 0,20, "
        + "taxa de prêmio c = " + f2(taxaPremio()) + ". Coeficiente de ajuste R = "
        + fmt(coefAjuste(), 9) + ". Com capital inicial u = 5000, "
        + "psi(5000) = <b>" + f6(psi(5000.0)) + "</b>, abaixo do limite de Lundberg "
        + f6(limiteLundberg(5000.0)) + ". Com u = 10000, psi = " + f6(psi(10000.0)) + ".</p>";
    s += "<h2>Cláusula 2 — Tábua de mortalidade</h2>";
    s += "<p>Gompertz-Makeham (tábua-modelo): e_0 = " + f2(esperancaVida(0))
        + " anos, e_65 = " + f2(esperancaVida(65)) + " anos.</p>";
    s += "<table><tr><th>idade</th><th>q_x</th><th>l_x</th></tr>" + linhas + "</table>";
    s += "<h2>Cláusula 3 — Prêmios</h2>";
    s += "<p>Temporário 40 anos, prazo 20, benefício 100000, juros de 4%: "
        + "prêmio puro anual <b>" + f2(premioPuro()) + "</b>, comercial "
        + f2(premioBruto()) + ". Vida inteira: " + f2(premioVidaInteira()) + " por ano.</p>";
    s += "<h2>Cláusula 4 — Reservas</h2>";
    s += "<p>Reserva prospectiva: t=0 → " + f2(reserva(0)) + ", t=5 → "
        + f2(reserva(5)) + ", t=10 → " + f2(reserva(10)) + ", t=20 → "
        + f2(reserva(20)) + ".</p>";
    s += "<h2>Cláusula 5 — Carteira</h2>";
    s += "<p>Poisson composto: E[S] = " + f2(carteiraMedia()) + ", desvio = "
        + f2(carteiraDesvio()) + ", VaR 99% ≈ " + f2(carteiraVar99()) + ".</p>";
    s += "<hr>";
    s += "<p><span class=\"selo\">SELO<br>ATUARIAL<br>391</span>"
        + "<span class=\"selo\">RISCO<br>CALCULADO</span></p>";
    s += "<p class=\"assinatura\">Assinado: o atuário de plantão, em Ballerina.</p>";
    s += "<p class=\"rodape\">ARA 391 · teoria atuarial em Ballerina · porta 3910 · "
        + "valores de estudo, não é apólice de verdade</p>";
    s += "</div></body></html>";
    return s;
}

// ---------- API JSON ----------
function cmdApi(string rota, float u) returns string {
    if rota == "resumo" {
        return "{\"projeto\":\"ARA 391\",\"tema\":\"teoria atuarial\","
            + "\"linguagem\":\"Ballerina\",\"porta\":3910,"
            + "\"psi_5000\":" + f6(psi(5000.0))
            + ",\"premio_puro\":" + f2(premioPuro())
            + ",\"e_0\":" + f2(esperancaVida(0)) + "}";
    }
    if rota == "ruina" {
        return "{\"u\":" + f2(u) + ",\"psi\":" + f6(psi(u))
            + ",\"limite_lundberg\":" + f6(limiteLundberg(u))
            + ",\"coef_ajuste\":" + fmt(coefAjuste(), 9)
            + ",\"coef_ajuste_gama\":" + fmt(coefAjusteGama(), 9)
            + ",\"taxa_premio\":" + f2(taxaPremio()) + "}";
    }
    if rota == "tabua" {
        float[] l = tabuaL();
        return "{\"q_30\":" + f6(qx(30)) + ",\"q_40\":" + f6(qx(40))
            + ",\"q_60\":" + f6(qx(60)) + ",\"q_90\":" + f6(qx(90))
            + ",\"l_40\":" + f2(l[40]) + ",\"l_65\":" + f2(l[65])
            + ",\"e_0\":" + f2(esperancaVida(0))
            + ",\"e_65\":" + f2(esperancaVida(65))
            + ",\"idade_mediana\":" + idadeMediana().toString() + "}";
    }
    if rota == "premios" {
        return "{\"a_temporario\":" + f6(aTemporario(IDADE, PRAZO))
            + ",\"anuidade\":" + f6(anuidade(IDADE, PRAZO))
            + ",\"premio_puro\":" + f2(premioPuro())
            + ",\"premio_bruto\":" + f2(premioBruto())
            + ",\"premio_vida_inteira\":" + f2(premioVidaInteira()) + "}";
    }
    if rota == "reservas" {
        return "{\"reserva_0\":" + f2(reserva(0))
            + ",\"reserva_5\":" + f2(reserva(5))
            + ",\"reserva_10\":" + f2(reserva(10))
            + ",\"reserva_15\":" + f2(reserva(15))
            + ",\"reserva_20\":" + f2(reserva(20)) + "}";
    }
    if rota == "carteira" {
        return "{\"media\":" + f2(carteiraMedia())
            + ",\"desvio\":" + f2(carteiraDesvio())
            + ",\"var_99\":" + f2(carteiraVar99())
            + ",\"prob_acima_150000\":" + f6(carteiraProbAcima(150000.0)) + "}";
    }
    return "{\"erro\":\"rota desconhecida\"}";
}

// ---------- testes internos ----------
int testesTotal = 0;
int testesFalhas = 0;

function verifica(string nome, boolean cond) {
    testesTotal += 1;
    if !cond {
        testesFalhas += 1;
        io:println("FALHOU: " + nome);
    }
}

function cmdTestes() returns string {
    testesTotal = 0;
    testesFalhas = 0;
    float[] l = tabuaL();
    // ruína (20)
    verifica("taxa de prêmio", aprox(taxaPremio(), 2400.0, 0.000001));
    verifica("prêmio esperado", aprox(LAMBDA * MU, 2000.0, 0.000001));
    verifica("carregamento", aprox(taxaPremio() - LAMBDA * MU, 400.0, 0.000001));
    verifica("R exponencial", aprox(coefAjuste(), 0.000166667, 0.000000001));
    verifica("psi(0)", aprox(psi(0.0), 0.833333, 0.000001));
    verifica("psi(1000)", aprox(psi(1000.0), 0.705401, 0.000001));
    verifica("psi(5000)", aprox(psi(5000.0), 0.362165, 0.000001));
    verifica("psi(10000)", aprox(psi(10000.0), 0.157396, 0.000001));
    verifica("psi(20000)", aprox(psi(20000.0), 0.029728, 0.000001));
    verifica("Lundberg 5000", aprox(limiteLundberg(5000.0), 0.434598, 0.000001));
    verifica("Lundberg domina psi", limiteLundberg(5000.0) > psi(5000.0));
    verifica("psi decrescente", psi(1000.0) > psi(5000.0) && psi(5000.0) > psi(10000.0));
    verifica("R gama", aprox(coefAjusteGama(), 0.000226765, 0.000000001));
    verifica("R gama maior", coefAjusteGama() > coefAjuste());
    float rg = coefAjusteGama();
    verifica("equação de Lundberg gama",
        aprox(LAMBDA * (fl:pow(1.0 - 500.0 * rg, -2.0) - 1.0), taxaPremio() * rg, 0.000001));
    verifica("simulação u=5000", aprox(simRuina(5000.0), 0.3728, 0.02));
    verifica("simulação u=0", aprox(simRuina(0.0), 0.8326, 0.02));
    verifica("theta maior, psi menor", psiTheta(5000.0, 0.4) < psi(5000.0));
    verifica("fator por 1000 de capital",
        aprox(fl:exp(-1000.0 * coefAjuste()), 0.846482, 0.000001));
    verifica("psi longe tende a zero", psi(100000.0) < 0.000001);
    // tábua (18)
    verifica("q0", aprox(qx(0), 0.000531, 0.000001));
    verifica("q30", aprox(qx(30), 0.001049, 0.000001));
    verifica("q40", aprox(qx(40), 0.001923, 0.000001));
    verifica("q60", aprox(qx(60), 0.010033, 0.000001));
    verifica("q90", aprox(qx(90), 0.154421, 0.000001));
    verifica("q crescente", qx(30) < qx(60) && qx(60) < qx(90));
    verifica("l30", aprox(l[30], 98002.46, 0.01));
    verifica("l40", aprox(l[40], 96663.81, 0.01));
    verifica("l65", aprox(l[65], 82982.94, 0.01));
    verifica("l80", aprox(l[80], 50437.09, 0.01));
    verifica("l decrescente", l[40] > l[65] && l[65] > l[90]);
    verifica("e0", aprox(esperancaVida(0), 77.01, 0.01));
    verifica("e40", aprox(esperancaVida(40), 38.83, 0.01));
    verifica("e65", aprox(esperancaVida(65), 17.53, 0.01));
    verifica("idade mediana", idadeMediana() == 81);
    verifica("sobrevivência 40-65", aprox(l[65] / l[40], 0.858470, 0.000001));
    verifica("d40", aprox(l[40] * qx(40), 185.86, 0.01));
    verifica("q100 menor que 1", qx(100) < 1.0 && qx(100) > 0.3);
    // prêmios (14)
    verifica("v", aprox(desconto(), 0.961538, 0.000001));
    verifica("A temporário", aprox(aTemporario(40, 20), 0.053770, 0.000001));
    verifica("anuidade temporária", aprox(anuidade(40, 20), 13.774483, 0.000001));
    verifica("prêmio único puro",
        aprox(BENEFICIO * aTemporario(40, 20), 5377.00, 0.01));
    verifica("prêmio puro", aprox(premioPuro(), 390.36, 0.01));
    verifica("prêmio bruto", aprox(premioBruto(), 600.40, 0.01));
    verifica("A vida inteira", aprox(aVidaInteira(40), 0.243818, 0.000001));
    verifica("anuidade vida inteira", aprox(anuidadeVidaInteira(40), 19.660723, 0.000001));
    verifica("prêmio vida inteira", aprox(premioVidaInteira(), 1240.13, 0.01));
    float dotal = fl:pow(desconto(), 20.0) * l[60] / l[40];
    verifica("dotal puro", aprox(dotal, 0.416442, 0.000001));
    verifica("identidade A = 1 - d*ä",
        aprox(aVidaInteira(40), 1.0 - (JUROS / (1.0 + JUROS)) * anuidadeVidaInteira(40), 0.000001));
    verifica("temporário mais barato", premioPuro() < premioVidaInteira());
    verifica("anuidade cresce com prazo", anuidade(40, 20) < anuidadeVidaInteira(40));
    verifica("equivalência temporário",
        aprox(premioPuro() * anuidade(40, 20), BENEFICIO * aTemporario(40, 20), 0.001));
    // reservas (10)
    verifica("reserva 0", aprox(reserva(0), 0.0, 0.01));
    verifica("reserva 1", aprox(reserva(1), 214.11, 0.01));
    verifica("reserva 5", aprox(reserva(5), 1001.87, 0.01));
    verifica("reserva 10", aprox(reserva(10), 1669.67, 0.01));
    verifica("reserva 15", aprox(reserva(15), 1586.48, 0.01));
    verifica("reserva 19", aprox(reserva(19), 491.40, 0.01));
    verifica("reserva 20", aprox(reserva(20), 0.0, 0.000001));
    verifica("reserva engorda e murcha",
        reserva(10) > reserva(5) && reserva(10) > reserva(15));
    float lhs5 = (reserva(5) + premioPuro()) * (1.0 + JUROS);
    float rhs5 = qx(45) * BENEFICIO + (1.0 - qx(45)) * reserva(6);
    verifica("recursão t=5", aprox(lhs5, rhs5, 0.001));
    float lhs10 = (reserva(10) + premioPuro()) * (1.0 + JUROS);
    float rhs10 = qx(50) * BENEFICIO + (1.0 - qx(50)) * reserva(11);
    verifica("recursão t=10", aprox(lhs10, rhs10, 0.001));
    // carteira (10)
    verifica("E[S]", aprox(carteiraMedia(), 100000.0, 0.001));
    verifica("desvio carteira", aprox(carteiraDesvio(), 20000.0, 0.001));
    verifica("Var carteira",
        aprox(carteiraDesvio() * carteiraDesvio(), 400000000.0, 1.0));
    verifica("coef variação", aprox(carteiraDesvio() / carteiraMedia(), 0.2, 0.000001));
    verifica("VaR 99", aprox(carteiraVar99(), 146526.96, 0.01));
    verifica("margem VaR", aprox(carteiraVar99() - carteiraMedia(), 46526.96, 0.01));
    verifica("P(S>150000)", aprox(carteiraProbAcima(150000.0), 0.006210, 0.00001));
    verifica("P(S>média) metade", aprox(carteiraProbAcima(100000.0), 0.5, 0.00001));
    verifica("prêmio carteira theta", aprox(1.2 * carteiraMedia(), 120000.0, 0.001));
    verifica("phi(0)", aprox(phiNormal(0.0), 0.5, 0.00001));
    int passaram = testesTotal - testesFalhas;
    return "Testes Ballerina: " + passaram.toString() + "/"
        + testesTotal.toString() + " passaram";
}

// ---------- entrada ----------
function parseNumero(string texto, float padrao) returns float {
    float|error v = fl:fromString(texto);
    if v is float {
        return v;
    }
    int|error n = intt:fromString(texto);
    if n is int {
        return <float>n;
    }
    return padrao;
}

public function main(string... args) {
    if args.length() == 0 {
        io:println(cmdAjuda());
        return;
    }
    string cmd = args[0];
    if cmd == "--version" || cmd == "versao" {
        io:println("ARA 391 1.0.0");
    } else if cmd == "demo" {
        io:println(cmdDemo());
    } else if cmd == "ruina" {
        float u = args.length() > 1 ? parseNumero(args[1], 5000.0) : 5000.0;
        io:println(cmdRuina(u));
    } else if cmd == "tabua" {
        io:println(cmdTabua());
    } else if cmd == "premios" {
        io:println(cmdPremios());
    } else if cmd == "reservas" {
        io:println(cmdReservas());
    } else if cmd == "carteira" {
        io:println(cmdCarteira());
    } else if cmd == "grafico" {
        io:println(cmdGrafico());
    } else if cmd == "pagina" {
        io:println(cmdPagina());
    } else if cmd == "api" {
        string rota = args.length() > 1 ? args[1] : "resumo";
        float u = args.length() > 2 ? parseNumero(args[2], 5000.0) : 5000.0;
        io:println(cmdApi(rota, u));
    } else if cmd == "testes" {
        io:println(cmdTestes());
    } else if cmd == "ajuda" || cmd == "--help" || cmd == "-h" {
        io:println(cmdAjuda());
    } else {
        io:println("Comando desconhecido: " + cmd);
        io:println(cmdAjuda());
    }
}
