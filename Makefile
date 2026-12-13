# Makefile do ARA 391 — Teoria atuarial em Ballerina.

.PHONY: build test demo grafico serve clean

build:
	./bin/ara391 --version

test:
	sh tests/testes.sh

demo:
	./bin/ara391 demo

grafico:
	./bin/ara391 grafico > assets/grafico.svg

serve:
	python3 src/web.py 3910

clean:
	rm -rf build
