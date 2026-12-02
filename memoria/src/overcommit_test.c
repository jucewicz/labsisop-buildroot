/*
 * overcommit_test: aloca blocos de 1 MiB SEM escrever neles (primeiro
 * programa do tutorial 4.1). Mede quanta memoria VIRTUAL o sistema aceita
 * prometer antes de o malloc falhar.
 *
 * Uso: overcommit_test [max_MiB]   (padrao: 4194304 MiB = 4 TiB)
 */

#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define BLOCO (1 << 20)	/* 1 MiB */

/* Guarda o ponteiro numa variavel volatile para o compilador nao eliminar o
 * malloc (o clang do NDK faz isso com -O2). */
void *volatile sumidouro;

int main(int argc, char **argv)
{
	long max = argc > 1 ? atol(argv[1]) : 4194304;
	long n = 0;

	while (n < max) {
		if ((sumidouro = malloc(BLOCO)) == NULL) {
			printf("malloc falhou apos %ld MiB (%s)\n", n, strerror(errno));
			fflush(stdout);
			return 0;
		}
		n++;
		if (n % 1024 == 0) {	/* imprime a cada 1 GiB */
			printf("%ld GiB\n", n / 1024);
			fflush(stdout);
		}
	}

	printf("limite do teste atingido: %ld MiB sem falha\n", n);
	return 0;
}
