package com.jrees.wowcompanion

import android.app.Activity
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.view.View
import org.json.JSONObject
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import org.robolectric.annotation.LooperMode
import org.robolectric.shadows.ShadowLooper
import java.io.File

/**
 * LevelSmith's virtual Thor, the bottom screen's half. It belongs to LevelSmith's repository and is only copied into a checkout of
 * DS Forever to run (tools/virtual_thor.sh), because it draws DS Forever's own Professions room.
 *
 * THOR_OUT holds the run test_thor.py played: for every step the lines the add-ons wrote to the game's log. They go through the app's
 * own reader (Wcb1Assembler) and store into the real room, which is drawn at the bottom screen's size. Each step says which words must
 * be on it. The routing below is CompanionHost's for the documents the room is made of; the rest of the app isn't running.
 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@LooperMode(LooperMode.Mode.PAUSED)
class LevelSmithBottomScreenTest {
    private val w = 1240
    private val h = 1080 - Strip.HEIGHT

    /** a canvas that also keeps the words drawn on it */
    private class Words(b: Bitmap) : Canvas(b) {
        val said = ArrayList<String>()
        /** scrolled or clipped away = not on the screen, so not said */
        private fun say(t: String, x: Float, y: Float, p: Paint) {
            val left = when (p.textAlign) { Paint.Align.CENTER -> x - p.measureText(t) / 2; Paint.Align.RIGHT -> x - p.measureText(t); else -> x }
            val c = clipBounds
            if (y <= c.bottom && y - p.textSize / 2 >= c.top && left < c.right && left + p.measureText(t) > c.left) said += t
        }
        override fun drawText(text: String, x: Float, y: Float, paint: Paint) { say(text, x, y, paint); super.drawText(text, x, y, paint) }
        override fun drawText(text: String, start: Int, end: Int, x: Float, y: Float, paint: Paint) {
            say(text.substring(start, end), x, y, paint); super.drawText(text, start, end, x, y, paint)
        }
        override fun drawText(text: CharSequence, start: Int, end: Int, x: Float, y: Float, paint: Paint) {
            say(text.subSequence(start, end).toString(), x, y, paint); super.drawText(text, start, end, x, y, paint)
        }
        override fun drawText(text: CharArray, index: Int, count: Int, x: Float, y: Float, paint: Paint) {
            say(String(text, index, count), x, y, paint); super.drawText(text, index, count, x, y, paint)
        }
        override fun drawTextRun(text: CharSequence, start: Int, end: Int, cs: Int, ce: Int, x: Float, y: Float, rtl: Boolean, paint: Paint) {
            say(text.subSequence(start, end).toString(), x, y, paint); super.drawTextRun(text, start, end, cs, ce, x, y, rtl, paint)
        }
    }

    @Test fun theRunOnTheBottomScreen() {
        val dir = System.getenv("THOR_OUT")?.let { File(it) }
        assumeTrue("THOR_OUT has no run", dir != null && File(dir, "steps.json").exists())
        val run = JSONObject(File(dir, "steps.json").readText())
        val app = RuntimeEnvironment.getApplication()
        Tr.init(app); Settings.init(app); Tr.setChoice(app, "en"); ProfessionsStore.init(app)
        val act = Robolectric.buildActivity(Activity::class.java).setup().get()
        val room = ProfessionsView(act)
        room.tapSink = { true }                                             // no game to tap
        act.setContentView(room)

        var guides = 0
        val seen = HashSet<String>()
        val bad = ArrayList<String>()
        val reader = Wcb1Assembler({ m ->
            seen += m.optString("type")
            when (m.optString("type")) {
                "prof" -> m.optJSONObject("p")?.let { ProfessionsStore.onProf(it, System.currentTimeMillis()) }
                "profrec" -> m.optJSONObject("p")?.let { ProfessionsStore.onBook(it, System.currentTimeMillis()) }
                "full" -> m.optJSONObject("bags")?.let { ProfessionsStore.onBags(it) }
                "lsguide" -> { guides++; ProfessionsStore.onGuide(m) }
            }
        }, { bad += it })

        val wrong = ArrayList<String>()
        val steps = run.getJSONArray("steps")
        for (i in 0 until steps.length()) {
            val s = steps.getJSONObject(i)
            val stem = "%02d-%s".format(i + 1, s.getString("name"))
            File(dir, "$stem.log").readLines().forEach { if (it.isNotEmpty()) reader.line(it) }
            // the player's page: the room's overview, or the profession's Guide tab
            if (s.getString("page") == "guide") room.showGuide(run.getInt("profession"), false)
            room.refresh()
            ShadowLooper.idleMainLooper()
            room.measure(View.MeasureSpec.makeMeasureSpec(w, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(h, View.MeasureSpec.EXACTLY))
            room.layout(0, 0, w, h)
            val pic = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            val c = Words(pic)
            room.draw(c)
            File(dir, "$stem-bottom.png").outputStream().use { pic.compress(Bitmap.CompressFormat.PNG, 100, it) }
            val said = c.said.joinToString(" ")
            File(dir, "$stem-bottom.txt").writeText(c.said.joinToString("\n") + "\n")
            val says = s.getJSONArray("says")
            for (k in 0 until says.length()) if (!said.contains(says.getString(k))) wrong += "$stem doesn't say \"${says.getString(k)}\": $said"
            val not = s.getJSONArray("not")
            for (k in 0 until not.length()) if (said.contains(not.getString(k))) wrong += "$stem says \"${not.getString(k)}\": $said"
        }
        assertTrue("the app read no guide from the log: $seen", guides > 0)
        assertTrue("lines the app couldn't read: ${reader.gaps} $bad", reader.gaps == 0)
        assertTrue(wrong.joinToString("\n"), wrong.isEmpty())
    }
}
