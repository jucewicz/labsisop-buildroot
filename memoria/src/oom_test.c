/*
 * oom_test: aloca blocos de 1 MiB e escreve 1 byte em cada pagina, forcando
 * o uso real de RAM (baseado no programa do professor, tutorial 4.1).
 *
 * Uso:
 *   oom_test          aloca ate o sistema matar o processo
 *   oom_test <MiB>    aloca <MiB> e fica parado segurando a memoria
 *
 * Diferencas para o programa original:
 *   - usa o tamanho de pagina real (sysconf), que pode nao ser 4 KiB;
 *   - imprime o tempo desde o inicio, para cruzar com o monitor de memoria;
 *   - faz fflush a cada linha, para a saida nao se perder quando o processo
 *     e morto.
 */

#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <unistd.h>

#define BLOCO (1 << 20)	/* 1 MiB */

/* O ponteiro vai para uma variavel volatile e as escritas sao volatile: sem
 * isso, o clang (NDK do Android) percebe que a memoria nunca e lida e
 * elimina o malloc e as escritas com -O2. */
void *volatile sumidouro;

static double agora_ms(void)
{
	struct timespec t;

	clock_gettime(CLOCK_MONOTONIC, &t);
	return t.tv_sec * 1e3 + t.tv_nsec / 1e6;
}

int main(int argc, char **argv)
{
	long pagina = sysconf(_SC_PAGESIZE);
	long limite = argc > 1 ? atol(argv[1]) : 0;	/* 0 = sem limite */
	double inicio = agora_ms();
	long n = 0;

	printf("pid=%d pagina=%ld bytes limite=%ld MiB\n", getpid(), pagina, limite);
	fflush(stdout);

	while (limite == 0 || n < limite) {
		volatile char *ptr = malloc(BLOCO);

		if (ptr == NULL) {
			printf("malloc falhou apos %ld MiB\n", n);
			return 1;
		}

		/* A primeira escrita em cada pagina causa um page fault, e so
		 * entao o kernel entrega uma pagina de RAM de verdade. */
		for (long i = 0; i < BLOCO; i += pagina)
			ptr[i] = 1;

		sumidouro = (void *)ptr;
		n++;
		printf("%.0f ms %ld MiB\n", agora_ms() - inicio, n);
		fflush(stdout);
	}

	printf("segurando %ld MiB\n", n);
	fflush(stdout);
	pause();	/* fica parado ate receber um sinal */

	return 0;
}
