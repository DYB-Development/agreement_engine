# frozen_string_literal: true

module AgreementEngine
  class Document < ActiveRecord::Base
    self.table_name = "agreement_engine_documents"

    has_rich_text :content

    validates :document_type, presence: true
    validates :version, presence: true, uniqueness: {scope: [:document_type, :subject_type, :subject_id]}
    validates :content, presence: true, unless: :content_hash

    scope :published, -> { where("effective_at <= ?", Time.current) }
    scope :draft, -> { where(effective_at: nil) }

    FROZEN = "Issued versions are frozen and cannot be changed or deleted."

    before_destroy :refuse_when_issued
    validate :unchanged_once_issued, on: :update
    validate :drawable_as_pdf, on: :create

    has_many :acceptances, -> { order(:accepted_at, :id) }, class_name: "AgreementEngine::Acceptance"

    belongs_to :page_version, class_name: "KeystoneUi::Pages::Version", optional: true
    belongs_to :lineage_version, class_name: "Lineage::Version", optional: true
    belongs_to :subject, polymorphic: true, optional: true

    before_create { self.code ||= SecureRandom.alphanumeric(20) }

    def to_param = code

    def self.issue!(type:, page_version:, version:, effective_at:, subject: nil, values: {}, period: nil)
      frozen_copy = {"slug" => page_version.page.slug, "number" => page_version.number, "document" => page_version.document, "values" => values, "period" => period.presence}
      transaction do
        create!(
          lineage_version: LegalDocument.of(type, subject).save_issued(frozen_copy),
          subject: subject,
          document_type: type.to_s,
          version: version,
          effective_at: effective_at,
          page_version: page_version,
          frozen_copy: frozen_copy,
          byte_form_version: ByteForm::VERSION,
          content_hash: ByteForm.digest(slug: frozen_copy["slug"], number: frozen_copy["number"], document: frozen_copy["document"], values: values, period: frozen_copy["period"])
        ).tap { |issued| issued.lineage_version.record.publish(issued.lineage_version) if issued.published? }
      end
    end

    def issue_in_place!(page_version)
      copy = {"slug" => page_version.page.slug, "number" => page_version.number, "document" => page_version.document, "values" => {}}
      update!(
        page_version: page_version,
        frozen_copy: copy,
        byte_form_version: ByteForm::VERSION,
        content_hash: ByteForm.digest(slug: copy["slug"], number: copy["number"], document: copy["document"])
      )
    end

    def self.current(document_type)
      found = newest_in_effect(document_type)
      return found unless found&.lineage_status == "draft"

      found.lineage_version.record.publish_due!
      newest_in_effect(document_type)
    end

    def self.newest_in_effect(document_type)
      where(document_type: document_type, subject_id: nil)
        .published
        .left_joins(:lineage_version)
        .select("agreement_engine_documents.*, lineage_versions.status AS lineage_status")
        .order(effective_at: :desc)
        .first
    end
    private_class_method :newest_in_effect

    def issued?
      content_hash.present?
    end

    def hash_intact?
      return true unless issued?

      copy = frozen_copy
      ByteForm.digest(slug: copy["slug"], number: copy["number"], document: copy["document"], values: copy["values"] || {}, period: copy["period"]) == content_hash
    end

    def source_moved?
      return false unless issued?

      source = KeystoneUi::Pages::Version.find_by(id: page_version_id)
      source.nil? || source.document != frozen_copy["document"]
    end

    def published?
      effective_at.present? && effective_at <= Time.current
    end

    private

    def unchanged_once_issued
      errors.add(:base, FROZEN) if content_hash_was.present? && changed?
    end

    def drawable_as_pdf
      return unless frozen_copy

      KeystoneUi::Pages::Operations.elements(frozen_copy["document"]).map { |element| KeystoneUi::Pages.catalog.find(element["key"]) }.uniq.each do |definition|
        errors.add(:base, "The #{definition.name} element cannot be drawn as a PDF, so this page cannot be issued") if definition && !definition.pdf
      end
    end

    def refuse_when_issued
      return unless issued?

      errors.add(:base, FROZEN)
      throw :abort
    end
  end
end
