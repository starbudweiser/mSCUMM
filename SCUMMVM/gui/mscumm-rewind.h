/* mSCUMM — rembobinage anti-impasse (GPL-3.0). */

#ifndef GUI_MSCUMM_REWIND_H
#define GUI_MSCUMM_REWIND_H

namespace GUI {

/** Appelé par le moteur avec la salle courante : sauvegarde à chaque changement de salle. */
void mscummRewindTick(int room);
/** Affiche les derniers points de retour et recharge celui choisi. */
void runMSCUMMRewind();

} // End of namespace GUI

#endif
