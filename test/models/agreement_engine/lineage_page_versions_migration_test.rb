require "test_helper"
require_relative "../../../db/migrate/20261208191317_point_agreement_engine_documents_at_lineage_page_versions"

class AgreementEngine::LineagePageVersionsMigrationTest < ActiveSupport::TestCase
  test "an issued document's page version points at the same page version in lineage's table after the upgrade" do
    connection = ActiveRecord::Base.connection
    connection.execute("INSERT INTO keystone_ui_pages_pages (name, slug, document, created_at, updated_at) VALUES ('Terms', 'terms-moved', '{}', '2026-11-04', '2026-11-04')")
    page_id = connection.select_value("SELECT id FROM keystone_ui_pages_pages WHERE slug = 'terms-moved'")
    connection.execute("INSERT INTO keystone_ui_pages_versions (page_id, number, document, status, created_at, updated_at) VALUES (#{page_id}, 1, '{}', 'live', '2026-11-04', '2026-11-04')")
    old_id = connection.select_value("SELECT id FROM keystone_ui_pages_versions WHERE page_id = #{page_id}")
    connection.execute("INSERT INTO lineage_versions (record_type, record_id, public_code, number, document, shape, status, created_at, updated_at) VALUES ('Article', 1, 'taken', 1, '{}', 1, 'live', '2026-11-01', '2026-11-01')")
    connection.execute("INSERT INTO lineage_versions (record_type, record_id, public_code, number, document, shape, status, created_at, updated_at) VALUES ('KeystoneUi::Pages::Page', #{page_id}, 'moved', 1, '{}', 1, 'live', '2026-11-04', '2026-11-04')")
    moved_id = connection.select_value("SELECT id FROM lineage_versions WHERE public_code = 'moved'")
    connection.execute("INSERT INTO agreement_engine_documents (document_type, version, page_version_id, created_at, updated_at) VALUES ('terms_of_service', '1.0', #{old_id}, '2026-11-04', '2026-11-04')")

    ActiveRecord::Migration.suppress_messages { PointAgreementEngineDocumentsAtLineagePageVersions.new.up }

    assert_equal moved_id, connection.select_value("SELECT page_version_id FROM agreement_engine_documents WHERE version = '1.0'")
  end
end
