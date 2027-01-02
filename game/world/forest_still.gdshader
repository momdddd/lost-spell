shader_type spatial;
// For things that cast shadows. Without wind in the code the lamps may keep
// their shadow map instead of drawing it again in every frame.
#define STILL
#include "res://world/forest.gdshaderinc"
