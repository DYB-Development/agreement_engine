# frozen_string_literal: true

module AgreementEngine
  class LegalDocument < ActiveRecord::Base
    self.table_name = "agreement_engine_legal_documents"

    include Lineage::Versioned

    versioned accounts: false, stale_drafts: :allowed

    belongs_to :subject, polymorphic: true, optional: true

    def self.of(type, subject = nil) = find_or_create_by!(document_type: type.to_s, subject: subject)

    def version_document = live_version&.document || {}

    def write_back(_changes) = nil

    def publish_due!
      Document.where(lineage_version: versions.where(status: :draft)).published.order(:effective_at, :id).each { |due| publish(due.lineage_version) }
    end

    def save_issued(frozen_copy) = save_version(started_from: live_version).tap { |version| version.update!(document: frozen_copy) }
  end
end
