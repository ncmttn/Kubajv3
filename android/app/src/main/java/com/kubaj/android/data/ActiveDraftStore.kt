package com.kubaj.android.data

import android.content.Context
import com.kubaj.android.domain.CalculationMethod
import com.kubaj.android.domain.DraftEntry
import java.io.File
import org.json.JSONArray
import org.json.JSONObject

class ActiveDraftStore(context: Context) {
    private val file = File(context.filesDir, "active_drafts.json")
    private val lock = Any()

    fun load(): List<DraftEntry> = synchronized(lock) {
        if (!file.exists()) return emptyList()
        return runCatching {
            val content = file.readText(Charsets.UTF_8)
            if (content.isBlank()) return emptyList()
            val array = JSONArray(content)
            buildList(array.length()) {
                for (i in 0 until array.length()) {
                    val obj = array.optJSONObject(i) ?: continue
                    val method = runCatching {
                        CalculationMethod.valueOf(obj.getString("method"))
                    }.getOrDefault(CalculationMethod.HUBER)
                    add(
                        DraftEntry(
                            id = obj.getString("id"),
                            diameterCm = obj.getDouble("diameterCm"),
                            lengthM = obj.getDouble("lengthM"),
                            quantity = obj.getInt("quantity"),
                            volumeM3 = obj.getDouble("volumeM3"),
                            method = method,
                            isHollow = obj.optBoolean("isHollow", false),
                            isLumber = obj.optBoolean("isLumber", false),
                            topDiameterCm = obj.optNullableDouble("topDiameterCm"),
                            midDiameterCm = obj.optNullableDouble("midDiameterCm"),
                            buttDiameterCm = obj.optNullableDouble("buttDiameterCm"),
                            lumberThicknessCm = obj.optNullableDouble("lumberThicknessCm"),
                            createdAt = obj.optLong("createdAt", System.currentTimeMillis())
                        )
                    )
                }
            }
        }.getOrDefault(emptyList())
    }

    fun save(entries: List<DraftEntry>) = synchronized(lock) {
        runCatching {
            val array = JSONArray()
            entries.forEach { entry ->
                val obj = JSONObject().apply {
                    put("id", entry.id)
                    put("diameterCm", entry.diameterCm)
                    put("lengthM", entry.lengthM)
                    put("quantity", entry.quantity)
                    put("volumeM3", entry.volumeM3)
                    put("method", entry.method.name)
                    put("isHollow", entry.isHollow)
                    put("isLumber", entry.isLumber)
                    entry.topDiameterCm?.let { put("topDiameterCm", it) }
                    entry.midDiameterCm?.let { put("midDiameterCm", it) }
                    entry.buttDiameterCm?.let { put("buttDiameterCm", it) }
                    entry.lumberThicknessCm?.let { put("lumberThicknessCm", it) }
                    put("createdAt", entry.createdAt)
                }
                array.put(obj)
            }
            val tmpFile = File(file.parentFile, "${file.name}.tmp")
            tmpFile.writeText(array.toString(), Charsets.UTF_8)
            if (!tmpFile.renameTo(file)) {
                tmpFile.copyTo(file, overwrite = true)
                tmpFile.delete()
            }
        }
    }

    private fun JSONObject.optNullableDouble(key: String): Double? =
        if (has(key) && !isNull(key)) optDouble(key).takeIf { !it.isNaN() } else null
}
