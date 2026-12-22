package com.kubaj.android.data

import android.content.Context
import androidx.room.Dao
import androidx.room.Database
import androidx.room.Delete
import androidx.room.Entity
import androidx.room.ForeignKey
import androidx.room.Index
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import androidx.room.Room
import androidx.room.RoomDatabase
import androidx.room.Update
import androidx.room.migration.Migration
import androidx.sqlite.db.SupportSQLiteDatabase
import kotlinx.coroutines.flow.Flow

@Entity(
    tableName = "folders",
    foreignKeys = [
        ForeignKey(
            entity = FolderEntity::class,
            parentColumns = ["id"],
            childColumns = ["parentId"],
            onDelete = ForeignKey.CASCADE
        )
    ],
    indices = [Index("parentId")]
)
data class FolderEntity(
    @androidx.room.PrimaryKey(autoGenerate = true) val id: Long = 0,
    val name: String,
    val parentId: Long? = null,
    val createdAt: Long = System.currentTimeMillis()
)

@Entity(
    tableName = "log_records",
    foreignKeys = [
        ForeignKey(
            entity = FolderEntity::class,
            parentColumns = ["id"],
            childColumns = ["folderId"],
            onDelete = ForeignKey.CASCADE
        )
    ],
    indices = [Index("folderId")]
)
data class LogRecordEntity(
    @androidx.room.PrimaryKey(autoGenerate = true) val id: Long = 0,
    val folderId: Long,
    val diameterCm: Double,
    val lengthM: Double,
    val quantity: Int,
    val volumeM3: Double,
    val calculationMethod: String,
    val isHollow: Boolean = false,
    val isLumber: Boolean = false,
    val topDiameterCm: Double? = null,
    val midDiameterCm: Double? = null,
    val buttDiameterCm: Double? = null,
    val lumberThicknessCm: Double? = null,
    val createdAt: Long = System.currentTimeMillis()
)

@Dao
interface KubajDao {
    @Query("SELECT * FROM folders ORDER BY createdAt, name")
    fun observeFolders(): Flow<List<FolderEntity>>

    @Query("SELECT * FROM log_records ORDER BY createdAt DESC")
    fun observeRecords(): Flow<List<LogRecordEntity>>

    @Insert
    suspend fun insertFolder(folder: FolderEntity): Long

    @Insert
    suspend fun insertRecords(records: List<LogRecordEntity>)

    @Update
    suspend fun updateRecord(record: LogRecordEntity)

    @Delete
    suspend fun deleteRecord(record: LogRecordEntity)

    @Delete
    suspend fun deleteFolder(folder: FolderEntity)

    @Query("DELETE FROM log_records WHERE id IN (:ids)")
    suspend fun deleteRecords(ids: List<Long>)
}

@Database(
    entities = [FolderEntity::class, LogRecordEntity::class],
    version = 2,
    exportSchema = true
)
abstract class KubajDatabase : RoomDatabase() {
    abstract fun dao(): KubajDao

    companion object {
        val MIGRATION_1_2 = object : Migration(1, 2) {
            override fun migrate(db: SupportSQLiteDatabase) {
                db.execSQL("PRAGMA foreign_keys = OFF")
                db.execSQL(
                    """
                    CREATE TABLE IF NOT EXISTS `folders_new` (
                        `id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL,
                        `name` TEXT NOT NULL,
                        `parentId` INTEGER,
                        `createdAt` INTEGER NOT NULL,
                        FOREIGN KEY(`parentId`) REFERENCES `folders`(`id`) ON UPDATE NO ACTION ON DELETE CASCADE
                    )
                    """.trimIndent()
                )
                db.execSQL(
                    """
                    INSERT INTO `folders_new` (`id`, `name`, `parentId`, `createdAt`)
                    SELECT `id`, `name`,
                        CASE
                            WHEN `parentId` IS NOT NULL AND `parentId` IN (SELECT `id` FROM `folders`)
                            THEN `parentId`
                            ELSE NULL
                        END,
                        `createdAt`
                    FROM `folders`
                    """.trimIndent()
                )
                db.execSQL("DROP TABLE `folders`")
                db.execSQL("ALTER TABLE `folders_new` RENAME TO `folders`")
                db.execSQL("CREATE INDEX IF NOT EXISTS `index_folders_parentId` ON `folders` (`parentId`)")
                db.execSQL("PRAGMA foreign_keys = ON")
            }
        }

        fun create(context: Context): KubajDatabase =
            Room.databaseBuilder(context, KubajDatabase::class.java, "kubaj.db")
                .addMigrations(MIGRATION_1_2)
                .fallbackToDestructiveMigration(false)
                .build()
    }
}
