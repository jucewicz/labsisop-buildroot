/* Programa indicado pelo professor (tutorial 4.1): escreve 1 byte por
 * pagina de 4 KiB em cada bloco de 1 MiB, ate o OOM. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define BLOCO (1 << 20) // 1 MiB
#define PAGINA 4096 // 4 KiB (tamanho padrão de página no Linux)

int main(void) {
    int n = 0;

    while (1) {
        char *ptr = malloc(BLOCO);
        if (ptr == NULL) {
            perror("malloc falhou antes do OOM");
            return 1;
        }

        // Escreve em cada página de 4 KiB para forçar o uso real de RAM física
        for (size_t i = 0; i < BLOCO; i += PAGINA) {
            ptr[i] = 1;
        }

        printf("Alocado e escrito: %d MiB\n", ++n);
    }

    return 0;
}
