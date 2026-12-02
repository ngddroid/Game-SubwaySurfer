package com.ngstudio.cometcouriers.ui.kit

import androidx.compose.foundation.Image
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import com.ngstudio.cometcouriers.R

/** Images rendered from the real 3D game by tools/art/booth.sh (portraits, district postcards). */
object Art {
    val portraits = listOf(
        listOf(R.drawable.portrait_0_0, R.drawable.portrait_0_1, R.drawable.portrait_0_2),
        listOf(R.drawable.portrait_1_0, R.drawable.portrait_1_1, R.drawable.portrait_1_2),
        listOf(R.drawable.portrait_2_0, R.drawable.portrait_2_1, R.drawable.portrait_2_2),
        listOf(R.drawable.portrait_3_0, R.drawable.portrait_3_1, R.drawable.portrait_3_2),
        listOf(R.drawable.portrait_4_0, R.drawable.portrait_4_1, R.drawable.portrait_4_2),
        listOf(R.drawable.portrait_5_0, R.drawable.portrait_5_1, R.drawable.portrait_5_2),
        listOf(R.drawable.portrait_6_0, R.drawable.portrait_6_1, R.drawable.portrait_6_2),
        listOf(R.drawable.portrait_7_0, R.drawable.portrait_7_1, R.drawable.portrait_7_2),
    )
    val districts = listOf(R.drawable.district_0, R.drawable.district_1, R.drawable.district_2, R.drawable.district_3, R.drawable.district_4, R.drawable.district_5)
}

@Composable
fun Portrait(courier: Int, outfit: Int, modifier: Modifier = Modifier) {
    Image(painterResource(Art.portraits[courier.coerceIn(0, 7)][outfit.coerceIn(0, 2)]), null, modifier, contentScale = ContentScale.Fit)
}

@Composable
fun DistrictPhoto(id: Int, modifier: Modifier = Modifier) {
    Image(painterResource(Art.districts[id.coerceIn(0, 5)]), null, modifier, contentScale = ContentScale.Crop)
}
