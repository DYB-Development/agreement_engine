class GiveAgreementEngineDocumentsLineageVersions < ActiveRecord::Migration[8.0]
  class IssuedDocument < ActiveRecord::Base
    self.table_name = "agreement_engine_documents"
  end

  class LegalDocument < ActiveRecord::Base
    self.table_name = "agreement_engine_legal_documents"
  end

  class Version < ActiveRecord::Base
    self.table_name = "lineage_versions"
  end

  def up
    [IssuedDocument, LegalDocument, Version].each(&:reset_column_information)
    IssuedDocument.where(lineage_version_id: nil).order(:id).group_by { |issued| [issued.document_type, issued.subject_type, issued.subject_id] }.each do |(type, subject_type, subject_id), issued|
      legal = LegalDocument.find_or_create_by!(document_type: type, subject_type: subject_type, subject_id: subject_id)
      in_effect = issued.select { |each| each.effective_at && each.effective_at <= Time.current }
      live = in_effect.max_by { |each| [each.effective_at, each.id] }
      issued.each { |each| give_version(each, legal, status_of(each, live, in_effect)) }
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end

  private

  def status_of(issued, live, in_effect)
    return "live" if issued == live

    in_effect.include?(issued) ? "superseded" : "draft"
  end

  def give_version(issued, legal, status)
    number = Version.where(record_type: "AgreementEngine::LegalDocument", record_id: legal.id).maximum(:number).to_i + 1
    version = Version.create!(record_type: "AgreementEngine::LegalDocument", record_id: legal.id, public_code: PublicCode.generate, number: number,
      document: issued.frozen_copy || {}, shape: 1, status: status, created_at: issued.created_at, updated_at: issued.updated_at)
    IssuedDocument.where(id: issued.id).update_all(lineage_version_id: version.id)
  end
end
