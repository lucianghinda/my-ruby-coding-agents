class UsageReportJob < ApplicationJob
  def perform(account)
    return unless account.active?

    report = UsageReport.new(account, period: Date.current.prev_month.all_month)
    AccountMailer.with(account: account, report: report).usage_report.deliver_now
  end
end
