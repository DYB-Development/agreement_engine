require "test_helper"
require_relative "../../../db/migrate/20261207210254_give_agreement_engine_documents_lineage_versions"

class AgreementEngine::LegalDocumentVersionsMigrationTest < ActiveSupport::TestCase
  def issued_before_lineage(version, effective_at)
    page = KeystoneUi::Pages::Page.create!(name: "Terms #{version}", slug: "terms-#{version.delete(".")}", document: KeystoneUi::Pages::Document.blank.merge("title" => "Terms"))
    page.publish
    AgreementEngine::Document.issue!(type: :terms_of_service, page_version: page.live_version, version: version, effective_at: effective_at).tap do |issued|
      issued.update_column(:lineage_version_id, nil)
    end
  end

  setup do
    @older = issued_before_lineage("1.0", 3.days.ago)
    @current = issued_before_lineage("2.0", 1.day.ago)
    @later = issued_before_lineage("3.0", 1.day.from_now)
    Lineage::Version.where(record_type: "AgreementEngine::LegalDocument").delete_all
  end

  test "documents issued before lineage get versions that are live, superseded or draft by their effective dates" do
    ActiveRecord::Migration.suppress_messages { GiveAgreementEngineDocumentsLineageVersions.new.up }

    assert_equal ["superseded", "live", "draft"], [@older, @current, @later].map { |issued| issued.reload.lineage_version.status }
  end

  test "each document issued before lineage keeps its frozen copy in its version" do
    ActiveRecord::Migration.suppress_messages { GiveAgreementEngineDocumentsLineageVersions.new.up }

    assert_equal @current.frozen_copy, @current.reload.lineage_version.document
  end
end
