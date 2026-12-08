class PointAgreementEngineDocumentsAtLineagePageVersions < ActiveRecord::Migration[8.0]
  def up
    return unless table_exists?(:keystone_ui_pages_versions)

    remove_foreign_key :agreement_engine_documents, :keystone_ui_pages_versions, column: :page_version_id if foreign_key_exists?(:agreement_engine_documents, :keystone_ui_pages_versions, column: :page_version_id)
    execute <<~SQL
      UPDATE agreement_engine_documents SET page_version_id = (
        SELECT lineage_versions.id FROM keystone_ui_pages_versions
        JOIN lineage_versions ON lineage_versions.record_type = 'KeystoneUi::Pages::Page'
          AND lineage_versions.record_id = keystone_ui_pages_versions.page_id
          AND lineage_versions.number = keystone_ui_pages_versions.number
        WHERE keystone_ui_pages_versions.id = agreement_engine_documents.page_version_id
      )
      WHERE page_version_id IS NOT NULL
    SQL
    add_foreign_key :agreement_engine_documents, :lineage_versions, column: :page_version_id, on_delete: :nullify
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
