# FinTrack

A full-stack personal finance tracker with machine-learning-powered savings forecasting and AI-generated trend insights. Visitors can explore an interactive demo right on the homepage without signing in, or create an account to import transactions, visualize spending trends, forecast savings 12 months ahead, and test lifestyle "what-if" scenarios.

**Live Demo:** [fintrack-production-998b.up.railway.app](https://fintrack-production-998b.up.railway.app/)

## Features

- **Try Before You Sign Up (Interactive Homepage Demo):** First-time visitors can immediately adjust What-If sliders, add sample expenses, and watch the 12-month linear regression forecast, category chart, and trend insights update in real time—no account required.
- **User Authentication & Financial Profile:** Secure account registration and sign-in powered by Devise, plus a Financial Profile page to track monthly income, savings goals, and an automatic monthly savings target calculator.
- **Transaction Tracking & CSV Import:** Add, edit, and delete transactions manually, or bulk-import bank exports via CSV (up to 5 MB / 10,000 rows per upload).
- **Automatic Categorization:** Keyword-based auto-categorization sorts transactions into categories like `Housing`, `Groceries`, `Eating Out`, `Transportation`, `Utilities`, `Entertainment`, `Health & Fitness`, and `Income` whenever a category isn't specified.
- **Interactive Data Visualizations:** Responsive Chart.js dashboards displaying 12-month net savings trends, expense breakdowns by category, cumulative forecast projections, and baseline-vs-scenario comparisons.
- **12-Month ML Savings Forecasts:** A Python machine learning service runs linear regression over historical monthly net savings to project your balance across the next 12 months.
- **Real-Time What-If Scenario Simulator:** Interactive sliders let you simulate adding extra monthly savings or reducing expenses by a percentage and compare the projected outcome against your baseline forecast.
- **AI Financial Insights (OpenAI API):** Generates plain-English, encouraging explanations of your recent cash flow, top spending categories, forecast, goal progress, and active what-if scenario via the OpenAI API (`gpt-6-luna` by default), with a built-in rule-based fallback if API credits aren't available.

## How It Works

1. **Ingest Transactions:** Users enter transactions manually or upload a CSV file with `date`, `description`, `amount` (negative for expenses, positive for income), and an optional `category` column.
2. **Categorize & Aggregate:** Uncategorized entries are automatically tagged by description keywords, then grouped by month and category to compute cash-flow metrics and KPIs.
3. **Forecast with Linear Regression:** `ForecastService` passes historical monthly net savings to the Python ML service (`ml_service/forecast.py`), which fits a linear regression model and predicts the next 12 months of net savings.
4. **Simulate What-If Scenarios:** Moving the dashboard sliders sends debounced requests to `POST /dashboard/simulate_scenario`, where `ScenarioService` recalculates cumulative balances against the baseline forecast in real time.
5. **Generate AI Insights:** Clicking **Get AI Insights** calls `AdviceService`, which builds a concise summary of the user's recent transactions, top spending categories, forecast, savings goal, and active scenario, then requests an educational explanation from the OpenAI Chat Completions API. Rate limiting prevents duplicate calls within one minute, and a built-in analyzer ensures the feature degrades gracefully if the API is unavailable.

## Tech Stack

| Layer | Technologies |
| --- | --- |
| **Backend** | Ruby on Rails 8.1 (MVC), ActiveRecord, Devise |
| **Frontend** | ERB, custom responsive CSS (Propshaft), Hotwire (Turbo/Stimulus), Chart.js |
| **Database** | PostgreSQL |
| **Machine Learning** | Python, scikit-learn, pandas, numpy (`ml_service/`) |
| **AI Integration** | OpenAI API (`gpt-6-luna` via HTTParty) with built-in fallback |
| **Deployment** | Railway |

## Key Routes

- `/` — Public landing page with interactive FinTrack demo (authenticated users see their dashboard)
- `/dashboard` — Personal KPIs, charts, 12-month forecast, what-if simulator, and AI insights
- `/transactions` — Full ledger with add, edit, delete, and `/transactions/upload` CSV import
- `/profile/edit` — Monthly income and savings goal settings
- `/users/sign_in` & `/users/sign_up` — Devise authentication pages

## CSV Format

Upload a comma-separated `.csv` file with the following headers (in any order):

```csv
date,description,amount,category
2026-01-15,Starbucks Coffee,-5.50,
2026-01-16,Monthly Salary,3000.00,Income
2026-01-17,Grocery Store,-45.23,Groceries
2026-01-18,Uber Ride,-12.00,
```

Leave `category` blank to let FinTrack categorize the row automatically.

## Local Setup

### Prerequisites
- Ruby (matching `.ruby-version`) and Bundler
- PostgreSQL
- Python 3 with `pip`

### Steps

1. **Install dependencies:**
   ```bash
   bundle install
   pip install -r ml_service/requirements.txt
   ```

2. **Configure environment variables:**
   Create a `.env` file (or export variables in your shell):
   ```env
   OPENAI_API_KEY=your_openai_api_key
   OPENAI_MODEL=gpt-6-luna # optional override
   ```

3. **Set up the database:**
   ```bash
   bin/rails db:prepare
   ```

4. **Run the server:**
   ```bash
   bin/rails server
   ```
   Open `http://localhost:3000` in your browser.

---

*Important: This is not financial advice. FinTrack is an educational tool only.*
