# FinTrack

A full-stack personal finance tracker with machine-learning-powered savings forecasting and AI-generated trend insights. Visitors can explore an interactive demo right on the homepage without signing in, or create an account to import transactions, visualize spending trends, forecast savings 12 months ahead, and test lifestyle "what-if" scenarios.

**Live Demo:** [fintrack-production-998b.up.railway.app](https://fintrack-production-998b.up.railway.app/)

## Screenshots

### Landing Page & Interactive Demo
First-time visitors land directly on a clean overview featuring a live, no-signup interactive demo. Users can move the What-If sliders to adjust extra monthly savings or expense reductions and watch the 12-month linear regression forecast chart, KPI cards, and category breakdown respond in real time, while **Sign In** and **Sign Up** remain clearly accessible in the navigation bar.

![FinTrack Homepage and Interactive Demo](screenshots/homepage.png)

### Personal Dashboard
Once signed in, the dashboard surfaces average monthly income, expenses, net savings, and total transactions across the past year. It pairs a 12-month net savings trend chart and auto-categorized expense doughnut chart with a linear regression projection summary and an **AI Financial Insights** card that explains your numbers and scenario impact in plain English.

![FinTrack Dashboard](screenshots/dashboard.png)

### Transactions Ledger
A clean, tabular ledger listing every recorded transaction with color-coded amounts for income and expenses, pill badges for auto-assigned or custom categories, and quick **Edit**, **Delete**, **Upload CSV**, and **+ Add Transaction** controls.

![FinTrack Transactions](screenshots/transactions.png)

### Financial Profile
Users can maintain their monthly income and optional savings goal target and timeframe. As values are entered, a live preview banner calculates the monthly savings target required to stay on pace.

![FinTrack Financial Profile](screenshots/financial_profile.png)

## Features

- **Try Before You Sign Up:** First-time visitors can explore an interactive dashboard preview right on the homepage before creating an account.
- **User Authentication & Financial Profile:** Secure registration and sign-in powered by Devise, plus a Financial Profile page with a live monthly savings target calculator.
- **Transaction Tracking & CSV Import:** Add, edit, and delete transactions manually, or bulk-import bank exports via CSV.
- **Automatic Categorization:** Keyword-based auto-categorization sorts uncategorized entries into categories like Housing, Groceries, Eating Out, Transportation, Utilities, Entertainment, Health & Fitness, and Income.
- **Interactive Data Visualizations:** Responsive Chart.js dashboards for monthly net savings trends, expense breakdowns, cumulative forecasts, and baseline-vs-scenario comparisons.
- **12-Month ML Savings Forecasts:** A Python machine learning service fits a linear regression model to historical monthly net savings to project your balance across the upcoming year.
- **Real-Time What-If Scenario Simulator:** Interactive sliders simulate adding extra monthly savings or trimming expenses by a percentage against your baseline forecast.
- **AI Financial Insights:** Generates plain-English explanations of your recent cash flow, top spending categories, forecast, goal progress, and active what-if scenario using the OpenAI API, with a built-in fallback if API credits are unavailable.

## How It Works

1. **Ingest Transactions:** Users enter transactions manually or upload a CSV file with dates, descriptions, amounts, and optional categories.
2. **Categorize & Aggregate:** Uncategorized entries are automatically tagged by description keywords, then grouped by month and category to compute cash-flow metrics and KPIs.
3. **Forecast with Linear Regression:** `ForecastService` passes historical monthly net savings to the Python ML service, which fits a linear regression model and predicts the next 12 months of net savings.
4. **Simulate What-If Scenarios:** Moving the dashboard sliders sends debounced requests to `POST /dashboard/simulate_scenario`, recalculating cumulative balances against the baseline forecast in real time.
5. **Generate AI Insights:** Clicking **Get AI Insights** calls `AdviceService`, which summarizes recent transactions, top spending categories, forecast totals, savings goals, and any active scenario, then requests an educational explanation from the OpenAI API. Rate limiting prevents duplicate calls within one minute, and a built-in analyzer keeps the feature working if the API is unavailable.

## Tech Stack

| Layer | Technologies |
| --- | --- |
| **Backend** | Ruby on Rails 8.1, ActiveRecord, Devise |
| **Frontend** | ERB, Propshaft CSS, Hotwire, Chart.js |
| **Database** | PostgreSQL |
| **Machine Learning** | Python, scikit-learn, pandas, numpy |
| **AI Integration** | OpenAI API, HTTParty |
| **Deployment** | Railway |

---

*Important: This is not financial advice. FinTrack is an educational tool only.*
