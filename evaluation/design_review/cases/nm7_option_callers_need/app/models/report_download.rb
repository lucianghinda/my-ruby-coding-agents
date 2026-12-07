class ReportDownload
  # Some mail clients cut attachment names after about 40 characters.
  FILENAME_STEM_LENGTH = 40

  def initialize(report)
    @report = report
  end

  def filename
    "#{Slug.generate(@report.title, max_length: FILENAME_STEM_LENGTH)}-#{@report.created_on.iso8601}.pdf"
  end
end
