class AdviceService
  def initialize(user, forecast = nil)
    @user = user
    @forecast = forecast || user.forecasts.recent.first
  end

  def generate_explanation(scenario: nil)
    unless @forecast
      return { success: false, error: "No forecast available to generate explanation" }
    end

    # Build context from real transactions, forecast, goals, and active scenario
    context = build_context(scenario)

    # Try OpenAI API if configured; fall back seamlessly to free built-in insights
    if ENV['OPENAI_API_KEY'].present?
      result = call_openai_api(context)
      return {
        success: true,
        explanation: result[:explanation],
        context_used: context,
        source: :openai
      } if result[:success]

      Rails.logger.warn("OpenAI unavailable (#{result[:error]}). Using free built-in financial insights fallback.")
    end

    {
      success: true,
      explanation: generate_local_explanation(context),
      context_used: context,
      source: :built_in
    }
  rescue => e
    { success: false, error: "Failed to generate explanation: #{e.message}" }
  end

  private

  def build_context(scenario)
    # Calculate statistics from recent transactions
    recent_transactions = @user.transactions.where("date >= ?", 3.months.ago)

    total_income = recent_transactions.select(&:income?).sum(&:amount)
    expense_transactions = recent_transactions.select(&:expense?)
    total_expenses = expense_transactions.sum { |t| t.amount.abs }

    avg_monthly_income = total_income / 3.0
    avg_monthly_expenses = total_expenses / 3.0
    avg_monthly_net = avg_monthly_income - avg_monthly_expenses
    savings_rate = avg_monthly_income.positive? ? ((avg_monthly_net / avg_monthly_income) * 100).round(1) : 0.0

    # Top spending categories (monthly average over past 3 months)
    top_categories = expense_transactions
      .group_by { |t| t.category.presence || "Uncategorized" }
      .transform_values { |txs| (txs.sum { |t| t.amount.abs } / 3.0).round(2) }
      .sort_by { |_cat, amt| -amt }
      .first(3)

    # Baseline forecast projection
    baseline_starting = @forecast.starting_balance
    baseline_ending = baseline_starting + @forecast.predicted_monthly_net_savings.sum
    baseline_total_savings = @forecast.predicted_monthly_net_savings.sum

    context = {
      avg_monthly_income: avg_monthly_income.round(2),
      avg_monthly_expenses: avg_monthly_expenses.round(2),
      avg_monthly_net_savings: avg_monthly_net.round(2),
      savings_rate: savings_rate,
      top_categories: top_categories,
      forecast_horizon: @forecast.forecast_horizon_months,
      baseline_starting_balance: baseline_starting.to_f.round(2),
      baseline_ending_balance: baseline_ending.to_f.round(2),
      baseline_total_savings: baseline_total_savings.to_f.round(2)
    }

    # Add scenario data if provided
    if scenario
      scenario_ending = baseline_starting + scenario[:adjusted_predictions].sum
      context.merge!(
        scenario_extra_savings: scenario[:extra_monthly_savings].to_f.round(2),
        scenario_expense_reduction: scenario[:expense_reduction_percent].to_f.round(1),
        scenario_ending_balance: scenario_ending.to_f.round(2),
        scenario_total_savings: scenario[:adjusted_predictions].sum.to_f.round(2),
        scenario_impact: (scenario_ending - baseline_ending).to_f.round(2)
      )
    end

    # Add user goals if set
    if @user.savings_goal_amount && @user.savings_goal_months
      context.merge!(
        savings_goal_amount: @user.savings_goal_amount.to_f.round(2),
        savings_goal_months: @user.savings_goal_months
      )
    end

    context
  end

  def generate_local_explanation(context)
    paragraphs = []

    horizon = context[:forecast_horizon]
    income = fmt(context[:avg_monthly_income])
    expenses = fmt(context[:avg_monthly_expenses])
    net = context[:avg_monthly_net_savings]
    total_savings = context[:baseline_total_savings]
    starting = fmt(context[:baseline_starting_balance])
    ending = fmt(context[:baseline_ending_balance])

    # Paragraph 1: Cash flow & forecast overview
    if net >= 0
      p1 = "Based on the last 3 months of activity, you're averaging #{income}/month in income and #{expenses}/month in expenses, " \
           "leaving a positive net savings of #{fmt(net)}/month (#{context[:savings_rate]}% savings rate). " \
           "Using linear regression on your historical trend, FinTrack projects your balance could grow from #{starting} " \
           "to #{ending} over the next #{horizon} months—adding about #{fmt(total_savings)} in total savings."
    else
      p1 = "Based on the last 3 months of activity, your average monthly expenses (#{expenses}) have exceeded your income (#{income}) " \
           "by #{fmt(net.abs)}/month. At this current pace, FinTrack's #{horizon}-month linear regression forecast projects " \
           "your balance moving from #{starting} to #{ending} (a net change of #{fmt(total_savings)}). " \
           "Even small monthly adjustments can help turn this trend positive."
    end
    paragraphs << p1

    # Paragraph 2: Top categories & savings goal progress
    insights = []
    if context[:top_categories].any?
      top_name, top_amt = context[:top_categories].first
      category_list = context[:top_categories].map { |name, amt| "#{name} (#{fmt(amt)}/mo)" }.join(", ")
      insights << "Your largest recent spending categories are #{category_list}. Reviewing #{top_name} is usually the fastest way to free up extra monthly cash flow."
    end

    if context[:savings_goal_amount] && context[:savings_goal_months]
      goal_amt = context[:savings_goal_amount]
      goal_months = context[:savings_goal_months]
      monthly_needed = goal_amt / goal_months.to_f
      projected_rate = total_savings / horizon.to_f

      if projected_rate >= monthly_needed
        insights << "You're on track for your #{fmt(goal_amt)} savings goal in #{goal_months} months (which needs about #{fmt(monthly_needed)}/month)."
      else
        gap = monthly_needed - projected_rate
        insights << "To reach your #{fmt(goal_amt)} goal in #{goal_months} months (#{fmt(monthly_needed)}/month), you'll want to close a gap of roughly #{fmt(gap)}/month."
      end
    end
    paragraphs << insights.join(" ") if insights.any?

    # Paragraph 3: Active What-If scenario impact
    if context[:scenario_impact] && context[:scenario_impact] != 0
      changes = []
      changes << "adding #{fmt(context[:scenario_extra_savings])}/month in extra savings" if context[:scenario_extra_savings].to_f > 0
      changes << "trimming expenses by #{context[:scenario_expense_reduction]}%" if context[:scenario_expense_reduction].to_f > 0
      change_text = changes.any? ? changes.join(" and ") : "your adjusted scenario"

      paragraphs << "With #{change_text}, your projected #{horizon}-month balance rises to #{fmt(context[:scenario_ending_balance])}—" \
                    "an improvement of #{fmt(context[:scenario_impact])} compared to your baseline forecast."
    end

    paragraphs << "Educational only: these automated insights are based on your historical FinTrack data and are not personalized financial advice."
    paragraphs.join("\n\n")
  end

  def fmt(amount)
    val = amount.to_f
    formatted = sprintf("%.2f", val.abs).reverse.gsub(/(\d{3})(?=\d)/, '\\1,').reverse
    val < 0 ? "-$#{formatted}" : "$#{formatted}"
  end

  def call_openai_api(context)
    api_key = ENV['OPENAI_API_KEY']

    unless api_key.present?
      return { success: false, error: "OpenAI API key not configured" }
    end

    # Build the prompt
    prompt = build_prompt(context)

    # Make API call
    response = HTTParty.post(
      'https://api.openai.com/v1/chat/completions',
      headers: {
        'Content-Type' => 'application/json',
        'Authorization' => "Bearer #{api_key}"
      },
      body: {
        model: ENV.fetch('OPENAI_MODEL', 'gpt-6-luna'),
        messages: [
          {
            role: 'system',
            content: 'You are an educational financial assistant helping users understand their savings projections. Provide clear, encouraging, and educational explanations. Never give investment advice. Always include a disclaimer that this is for educational purposes only.'
          },
          {
            role: 'user',
            content: prompt
          }
        ],
        reasoning_effort: 'none',
        max_completion_tokens: 400
      }.to_json,
      timeout: 30
    )

    if response.success?
      result = JSON.parse(response.body, symbolize_names: true)
      explanation = result.dig(:choices, 0, :message, :content)

      if explanation.present?
        { success: true, explanation: explanation }
      else
        { success: false, error: "OpenAI returned an empty explanation." }
      end
    else
      error_message = response.parsed_response&.dig('error', 'message') || 'Unknown error'
      { success: false, error: "OpenAI API error: #{error_message}" }
    end
  rescue HTTParty::Error => e
    { success: false, error: "API request failed: #{e.message}" }
  rescue JSON::ParserError => e
    { success: false, error: "Failed to parse API response: #{e.message}" }
  rescue => e
    { success: false, error: "Unexpected error: #{e.message}" }
  end

  def build_prompt(context)
    prompt = "A user has the following financial data:\n\n"
    prompt += "Average monthly income: $#{context[:avg_monthly_income]}\n"
    prompt += "Average monthly expenses: $#{context[:avg_monthly_expenses]}\n"
    prompt += "Average monthly net savings: $#{context[:avg_monthly_net_savings]}\n\n"

    prompt += "Current forecast (#{context[:forecast_horizon]} months):\n"
    prompt += "- Starting balance: $#{context[:baseline_starting_balance]}\n"
    prompt += "- Projected ending balance: $#{context[:baseline_ending_balance]}\n"
    prompt += "- Expected total savings: $#{context[:baseline_total_savings]}\n\n"

    if context[:scenario_extra_savings] || context[:scenario_expense_reduction]
      prompt += "User is considering changes:\n"
      prompt += "- Extra monthly savings: $#{context[:scenario_extra_savings]}\n" if context[:scenario_extra_savings]
      prompt += "- Expense reduction: #{context[:scenario_expense_reduction]}%\n" if context[:scenario_expense_reduction]
      prompt += "\nWith these changes:\n"
      prompt += "- New projected ending balance: $#{context[:scenario_ending_balance]}\n"
      prompt += "- Impact: $#{context[:scenario_impact]}\n\n"
    end

    if context[:savings_goal_amount]
      prompt += "User's savings goal: $#{context[:savings_goal_amount]} in #{context[:savings_goal_months]} months\n\n"
    end

    prompt += "Provide a brief, encouraging explanation (2-3 paragraphs) of:\n"
    prompt += "1. What the forecast means for the user\n"
    prompt += "2. Whether they're on track for their goals (if set)\n"
    if context[:scenario_impact]
      prompt += "3. How the proposed changes would impact their savings\n"
    end
    prompt += "\nEnd with a one-sentence educational disclaimer."

    prompt
  end
end
