class CreateAgreementEngineLegalDocuments < ActiveRecord::Migration[8.0]
  def change
    create_table :agreement_engine_legal_documents do |t|
      t.string :document_type, null: false
      t.references :subject, polymorphic: true
      t.timestamps
    end
    add_index :agreement_engine_legal_documents, [:document_type, :subject_type, :subject_id], unique: true, name: "index_agreement_engine_legal_documents_on_type_and_subject"
    add_reference :agreement_engine_documents, :lineage_version, foreign_key: {to_table: :lineage_versions}
  end
end
