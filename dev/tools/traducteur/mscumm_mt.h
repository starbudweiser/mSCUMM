/* mSCUMM — traducteur anglais → français hors ligne (Bergamot), interface C. */
#ifndef MSCUMM_MT_H
#define MSCUMM_MT_H

#ifdef __cplusplus
extern "C" {
#endif

/* Charge le modèle du dossier donné. 0 en cas d'échec. */
int mscumm_mt_load(const char *model_dir);

/* Traduit une réplique UTF-8. Renvoie la longueur écrite, 0 en cas d'échec. */
int mscumm_mt_translate(const char *english, char *french, int size);

#ifdef __cplusplus
}
#endif

#endif
