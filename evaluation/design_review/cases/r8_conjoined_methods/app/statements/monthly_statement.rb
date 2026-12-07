class MonthlyStatement
  def initialize(account, month)
    @account = account
    @month = month
  end

  def to_text
    load_entries
    compute_totals
    build_lines
    @lines.join("\n")
  end

  private

  def load_entries
    @entries = @account.entries.where(posted_on: @month.all_month).order(:posted_on, :id).to_a
  end

  def compute_totals
    @credits_cents = @entries.select { |entry| entry.amount_cents.positive? }.sum(&:amount_cents)
    @debits_cents = @entries.select { |entry| entry.amount_cents.negative? }.sum(&:amount_cents)
  end

  def build_lines
    @lines = @entries.map { |entry| "#{entry.posted_on.iso8601}  #{entry.description}  #{entry.amount_cents}" }
    @lines << "Credits: #{@credits_cents}"
    @lines << "Debits: #{@debits_cents}"
  end
end
