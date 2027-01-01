#pragma once
#include "model.hpp"

// Rotate the just-played direction to the left, then remove the up/down
// reflection. The canonical key fits in 48 bits for boards up to rank 7.
inline Board canonical(Board u, int dir) {
    if (!(dir&1)) u=transpose(u);
    if (dir==1 || dir==2) {
        u=((u&0x0f0f0f0f0f0f0f0fULL)<<4)|((u>>4)&0x0f0f0f0f0f0f0f0fULL);
        u=((u&0x00ff00ff00ff00ffULL)<<8)|((u>>8)&0x00ff00ff00ff00ffULL);
    }
    Board w=(u<<32)|(u>>32);
    w=((w&0x0000ffff0000ffffULL)<<16)|((w>>16)&0x0000ffff0000ffffULL);
    return u<w?u:w;
}
inline Board key48(Board u) {
    Board k=0;
    for(int i=15;i>=0;--i) k=(k<<3)|((u>>(4*i))&7);
    return k;
}
