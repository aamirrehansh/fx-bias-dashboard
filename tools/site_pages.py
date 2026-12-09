"""Content of the PairPulse static pages (9-Dec-2026, AdSense readiness).

Each page: slug (path without .html), title, description (meta), body (HTML), optional 'kind' ('legal'|'info'|'article').
Rule from Aamir (9 Dec): explain the method richly, but never the numbers needed to rebuild it
(no exact factor weights, thresholds, Fib levels, trigger or stop rules). No balances, $ amounts, lots or risk %.
"""

CONTACT_EMAIL = "aamirrehansh@gmail.com"
UPDATED = "9 December 2026"

INFO = [
    {
        "slug": "about",
        "title": "About PairPulse",
        "description": "What PairPulse is, who builds it, and how the weekly FX bias dashboard is meant to be used.",
        "body": """
<p class="lede">PairPulse is an educational FX market dashboard. Each week it summarises the relative strength of the eight major currencies and shows which currency pairs have the clearest fundamental and technical picture.</p>
<p>It is not a broker, not a signal service and not investment advice. It is a research notebook made public: the same screens the author uses to prepare his own trading week, with the account details removed.</p>

<h2>What you will find here</h2>
<ul>
<li><b>The dashboard.</b> Currency strength, factor breakdowns, the 28 major pairs ranked by score, the economic news of the week, week-by-week history and a performance record.</li>
<li><b><a href="learn/">Learn</a>.</b> Short, plain-language articles that explain every number on the dashboard: how the bias is built, what a retracement is, why a setup can say WAIT, what the COT report shows, and more.</li>
<li><b><a href="methodology.html">Methodology</a>.</b> How the weekly model and the technical checks fit together.</li>
<li><b><a href="performance-methodology.html">Performance methodology and risk disclosure</a>.</b> How results are measured, what they include and what they leave out.</li>
</ul>

<h2>Who is behind it</h2>
<p>PairPulse is built and maintained by Aamir, an independent retail FX trader based in Pakistan. The model started in October 2026 as a weekly spreadsheet built from public economic data and grew into this dashboard. It is a personal project with no outside investors, no managed accounts and no paid tier.</p>

<h2>How it is updated</h2>
<p>A new weekly plan is published every Sunday before the market opens. During the week, an automated monitor re-scores the model as economic data is released and publishes the result here, usually every few minutes while the market is open. The time of the last update is shown at the top of the dashboard. If that time is old, treat the page as delayed.</p>

<h2>How to use it responsibly</h2>
<p>Use PairPulse to understand the market, to check your own analysis against an independent view, and to learn the ideas behind it. Do not copy trades from it. Prices on your broker will differ, your risk tolerance is your own, and a model that worked last month can fail next month. Please read the <a href="disclaimer.html">financial disclaimer</a> before you use any of the data.</p>

<h2>Get in touch</h2>
<p>Questions, corrections or ideas are welcome on the <a href="contact.html">contact page</a>.</p>
""",
    },
    {
        "slug": "methodology",
        "title": "Methodology: how PairPulse builds the weekly bias",
        "description": "How PairPulse combines fundamentals, macro, COT positioning, news surprises and seasonality into currency strength, and how Dow structure and Fibonacci pullbacks time entries.",
        "body": """
<p class="lede">PairPulse works in two layers. A weekly <b>fundamental layer</b> decides which currencies should be strong or weak. A <b>technical layer</b> decides whether price agrees and whether there is a sensible place to act.</p>
<div class="box"><p>This page explains every ingredient and how they fit together. The exact weights, thresholds and trade rules are the author's own and are not published. Nothing here is a recommendation to trade.</p></div>

<h2>1. The weekly cycle</h2>
<p>Every Sunday the model is rebuilt from the latest data and a plan for the week is published. From Monday to Friday the plan is re-scored automatically when new information arrives: economic releases, a daily macro recap and, when it is published on Friday, new positioning data. The Sunday plan is kept unchanged so the week can be judged against what was known in advance.</p>

<h2>2. Five factors per currency</h2>
<p>Each of the eight major currencies (USD, EUR, GBP, JPY, CHF, CAD, AUD, NZD) gets a score for five factors. Each factor is scaled to the same range so they can be combined, then blended into one <b>currency strength</b> number. Fundamentals and macro carry most of the weight; positioning, news and seasonality refine the picture.</p>

<h3>Fundamentals</h3>
<p>The fundamental factor tracks the direction of each economy's data over recent months. It combines three views: an overall economic score and how it changed since the previous week, the balance of the latest releases (how many beat versus missed), and a conditional reading that compares each new figure with the recent average of that indicator rather than only the last print. A currency whose data keeps improving scores positive even if one release disappoints.</p>

<h3>Macro</h3>
<p>Macro is the market narrative: central bank expectations, risk appetite, energy and geopolitical themes. A Sunday assessment is combined with a twice-daily pulse taken from a public daily forex market recap, so the factor reacts within the week when the story changes.</p>

<h3>Positioning (COT)</h3>
<p>The weekly Commitments of Traders report from the U.S. CFTC shows how large speculators are positioned in currency futures. PairPulse looks at how fast their net position is changing, where it sits within its own multi-month range, and how it ranks against the other currencies. Very stretched positioning is read with caution, because crowded trades tend to reverse. See <a href="learn/cot-report-explained.html">the COT report explained</a>.</p>

<h3>News</h3>
<p>Scheduled economic releases are scored by their <b>surprise</b>: the actual figure against the forecast. Only high-impact releases count, and the size of the surprise is measured against how much that indicator usually misses, so a small miss on a noisy indicator counts less than a rare miss on a stable one. The most market-moving releases (jobs, inflation, central bank decisions) count more. See <a href="learn/why-news-surprises-matter.html">why news surprises matter</a>.</p>

<h3>Seasonality</h3>
<p>Some currencies show repeatable tendencies in certain months. The seasonal factor combines how often a currency rose in the same month over the past decade with how stretched the current month already is. It has the smallest influence on the final score. See <a href="learn/currency-seasonality.html">currency seasonality</a>.</p>

<h2>3. From currencies to pairs</h2>
<p>A pair's score is the strength of its base currency minus the strength of its quote currency. The 28 major crosses are ranked by this score. The strongest positive scores are buy candidates, the strongest negative scores are sell candidates. A short list of the clearest pairs, usually six to eight a week, is carried into the technical layer, split into a <b>trade</b> tier and a <b>watch</b> tier. See <a href="learn/how-currency-strength-is-calculated.html">how currency strength is calculated</a>.</p>

<h2>4. Technical confirmation</h2>
<h3>Dow structure</h3>
<p>Trend is read with Dow theory: an uptrend makes higher highs and higher lows, a downtrend makes lower lows and lower highs. PairPulse uses its own structure engine to mark these swing points consistently on the daily (D1) and hourly (H1) charts. The daily trend must agree with the weekly bias before a pair is considered tradeable. See <a href="learn/dow-theory-higher-lows-lower-highs.html">higher lows and lower highs</a>.</p>
<h3>Fibonacci pullbacks</h3>
<p>Inside an agreeing trend, the model waits for price to pull back into a retracement zone of the latest swing, drawn in the direction of the bias. A pullback that is too shallow offers poor value; one that is too deep suggests the trend is failing. See <a href="learn/what-is-d1-retracement.html">what D1 retracement means</a> and <a href="learn/fibonacci-retracements-explained.html">Fibonacci retracements explained</a>.</p>
<h3>Entry triggers</h3>
<p>Touching the zone is not enough. A setup needs a confirming hourly candle that <i>closes</i> back in the trend direction; a wick alone is treated as a false alarm. A second, rarer trigger covers strong trends that never pull back: it waits for the hourly structure to turn in the bias direction with momentum confirming. Entries happen on the hourly chart or higher; the model is built for swing trades, not scalping.</p>
<h3>Exits and protection</h3>
<p>Every trade has a stop beyond the structure that would prove the idea wrong and a fixed reward-to-risk target. A few practical guards apply: a limit on how many times one pair can be traded in a week, no new entries shortly before the weekly close, and special handling of stops around the daily rollover, when spreads on some pairs widen sharply.</p>

<h2>5. Risk tiers</h2>
<p>Position size follows conviction. Pairs with the strongest agreement across factors trade at the full risk band; weaker or counter-cycle setups use a reduced band. See <a href="learn/full-low-trend-risk.html">FULL, LOW and TREND risk</a>. Exact percentages are account-specific and not published.</p>

<h2>6. Automation</h2>
<p>The technical checks run in an Expert Advisor (EA) on MetaTrader 5. It scans the shortlisted pairs at every hourly close, shows each pair's status (WAIT, SETUP, ENTRY and so on) and, on the account shown publicly, places trades by the rules above. The dashboard reads the EA's published status. See <a href="learn/why-a-setup-shows-wait.html">why a setup can show WAIT</a>.</p>

<h2>7. How results are judged</h2>
<p>The model's direction is checked every week against reference prices, and every trade of the public account is listed, wins and losses alike. See <a href="performance-methodology.html">performance methodology and risk disclosure</a>.</p>

<h2>8. What the model cannot do</h2>
<ul>
<li>It cannot foresee unscheduled shocks: interventions, surprise central bank moves, geopolitical events.</li>
<li>It is weekly. A correct weekly bias can still lose on a single trade because of timing.</li>
<li>Its history is short (since October 2026). Short samples can flatter or punish any method.</li>
<li>Its inputs can be revised, late or wrong.</li>
</ul>
""",
    },
    {
        "slug": "contact",
        "title": "Contact",
        "description": "How to contact the author of PairPulse.",
        "body": f"""
<p class="lede">PairPulse is run by one person. Email is the best way to reach me.</p>
<div class="box ok"><p><b>Email:</b> <a href="mailto:{CONTACT_EMAIL}">{CONTACT_EMAIL}</a></p></div>
<h2>Good reasons to write</h2>
<ul>
<li>You found an error in the data, a broken page or a confusing explanation.</li>
<li>You have a question about how a number on the dashboard is calculated (within the limits of the <a href="methodology.html">methodology</a> page).</li>
<li>You want to suggest a new article for the <a href="learn/">Learn</a> section.</li>
<li>Press, partnership or data-provider enquiries.</li>
</ul>
<h2>What I cannot do</h2>
<p>I cannot give personal investment advice, tell you whether to buy or sell anything, manage money or review your account. PairPulse is educational. Please read the <a href="disclaimer.html">financial disclaimer</a>.</p>
<p>You can also leave a public star rating and comment on the <a href="./#reviews">Reviews</a> tab of the dashboard.</p>
""",
    },
    {
        "slug": "privacy",
        "kind": "legal",
        "title": "Privacy policy",
        "description": "What data PairPulse collects, which third-party services it uses, and your choices.",
        "body": f"""
<p class="meta">Last updated {UPDATED}</p>
<p>PairPulse is a static website. It has no user accounts, no sign-up and no payment system. This policy explains the little data that is processed when you visit.</p>

<h2>1. Who is responsible</h2>
<p>PairPulse is operated by Aamir (contact: <a href="mailto:{CONTACT_EMAIL}">{CONTACT_EMAIL}</a>).</p>

<h2>2. Visitor statistics (GoatCounter)</h2>
<p>We count visits with <a href="https://www.goatcounter.com/" rel="noopener">GoatCounter</a>, a privacy-friendly analytics service. It sets <b>no cookies</b>. For each page view it records the page address, the referring site, the browser and screen size, and an approximate country derived from your IP address. The IP address itself is not stored. Statistics are used only to understand how many people use the site and which pages help them. You can opt out on a device by opening any page with <code>?nocount</code> added to the address once.</p>

<h2>3. Reviews (Google Forms)</h2>
<p>If you submit a review on the Reviews tab, the name you type (optional), your star rating and your comment are sent to a Google Form and stored in a Google Sheet owned by the site author. Google processes this data under the <a href="https://policies.google.com/privacy" rel="noopener">Google Privacy Policy</a>. Reviews are shown publicly only after the author approves them. Do not include personal contact details in a review. To have a review removed, email us.</p>

<h2>4. Data stored on your device</h2>
<p>The dashboard works offline. To do that it stores data in your browser's local storage and cache: the dashboard files, downloaded price history, your selected week and tab, notification settings, and a flag that a review was sent. This data stays on your device. You can delete it at any time by clearing the site data in your browser.</p>

<h2>5. Other services the page contacts</h2>
<ul>
<li><b>GitHub</b> (github.io, api.github.com, raw.githubusercontent.com) hosts the site and the live data files. GitHub may log your IP address as part of normal web hosting; see the GitHub privacy statement.</li>
<li><b>Frankfurter</b> (api.frankfurter.dev) supplies European Central Bank reference exchange rates used for performance charts.</li>
<li><b>Google</b> (docs.google.com) serves the review form and the approved reviews list.</li>
</ul>
<p>We do not sell, rent or share personal data with anyone else.</p>

<h2>6. Notifications</h2>
<p>If you allow browser notifications, alerts are generated inside your browser from the public data. No push subscription or personal identifier is sent to us.</p>

<h2>7. Advertising</h2>
<p>The site does not show advertising today. If advertising (for example Google AdSense) is added later on article pages, third-party vendors including Google may use cookies to serve ads based on prior visits to this and other websites. This policy will be updated before that happens, with links to opt out of personalised advertising at <a href="https://adssettings.google.com" rel="noopener">Google Ads Settings</a>.</p>

<h2>8. Children</h2>
<p>PairPulse is intended for adults. It is not directed at children under 18.</p>

<h2>9. Your rights and changes</h2>
<p>You can ask what data we hold about you, or ask us to delete a review, by email. If this policy changes, the new date appears at the top of this page.</p>
""",
    },
    {
        "slug": "terms",
        "kind": "legal",
        "title": "Terms of use",
        "description": "The terms that apply when you use the PairPulse website and dashboard.",
        "body": f"""
<p class="meta">Last updated {UPDATED}</p>
<p>By using PairPulse you agree to these terms. If you do not agree, please do not use the site.</p>

<h2>1. Educational purpose only</h2>
<p>PairPulse provides general market information and educational content. It is not financial, investment, tax or legal advice, and it is not an offer or solicitation to buy or sell any financial instrument. See the <a href="disclaimer.html">financial disclaimer</a>.</p>

<h2>2. No warranty</h2>
<p>The site and its data are provided "as is" and "as available". Data may be delayed, incomplete, revised or wrong. We do not guarantee that the site will be available, error-free or up to date.</p>

<h2>3. Your responsibility</h2>
<p>You are solely responsible for your own trading and investment decisions and for complying with the laws that apply to you. Trading foreign exchange and CFDs on margin carries a high level of risk and may not be suitable for you.</p>

<h2>4. Limitation of liability</h2>
<p>To the fullest extent permitted by law, the author of PairPulse is not liable for any loss or damage, including loss of money, profit or data, arising from your use of, or reliance on, the site or its content.</p>

<h2>5. Intellectual property</h2>
<p>The PairPulse name, logo, articles and dashboard design are the author's work. You may share links and quote short passages with attribution. You may not republish the data feeds or articles in bulk, sell them, or present them as your own.</p>

<h2>6. Acceptable use</h2>
<p>Do not attempt to disrupt the site, overload its data sources, or submit unlawful, abusive or misleading reviews. Reviews may be edited or removed at the author's discretion.</p>

<h2>7. Third-party links and services</h2>
<p>The site links to and uses third-party services (see the <a href="privacy.html">privacy policy</a>). We are not responsible for their content or practices. Any mention of a broker or prop firm describes where the author's own account runs; it is not an endorsement or referral.</p>

<h2>8. Changes</h2>
<p>These terms may change. The date at the top shows the latest version. Continued use after a change means you accept the new terms.</p>

<h2>9. Contact</h2>
<p><a href="mailto:{CONTACT_EMAIL}">{CONTACT_EMAIL}</a></p>
""",
    },
    {
        "slug": "disclaimer",
        "kind": "legal",
        "title": "Financial disclaimer",
        "description": "PairPulse is educational and not investment advice. Read this before using any data from the site.",
        "body": f"""
<p class="meta">Last updated {UPDATED}</p>
<div class="box warn"><p><b>PairPulse is an educational FX market dashboard. It is not investment advice.</b> Nothing on this website is a recommendation to buy, sell or hold any currency, CFD or other financial instrument.</p></div>

<h2>High risk</h2>
<p>Trading foreign exchange and CFDs on margin carries a high level of risk. Leverage can work against you as well as for you, and you can lose more than you expect, quickly. Most retail traders lose money. Only trade with money you can afford to lose, and consider independent advice from a licensed professional.</p>

<h2>No personal advice</h2>
<p>The bias scores, setups, alerts and trade examples on PairPulse are produced by a general model. They do not take into account your objectives, financial situation, experience or needs.</p>

<h2>Not a licensed adviser</h2>
<p>The author is an independent trader, not a licensed investment adviser, broker or portfolio manager, and does not manage money for others.</p>

<h2>Past performance</h2>
<p><b>Past performance does not guarantee future results.</b> Results shown on the site cover a short period, may come from hypothetical calculations or a prop-firm account, and may not be repeatable. See <a href="performance-methodology.html">performance methodology and risk disclosure</a>.</p>

<h2>Data accuracy</h2>
<p>Data comes from third-party sources and automated processes. It can be delayed, revised or wrong. Always check prices and news with your own broker and official sources before acting.</p>

<h2>Brokers and prop firms</h2>
<p>Where a broker or prop firm is named, it is only to describe where the author's account runs. It is not an endorsement, and PairPulse receives no payment from it.</p>
""",
    },
    {
        "slug": "performance-methodology",
        "kind": "legal",
        "title": "Performance methodology and risk disclosure",
        "description": "How PairPulse measures model accuracy and trade results, what is included and excluded, and the risks of relying on them.",
        "body": f"""
<p class="meta">Last updated {UPDATED}</p>
<div class="box warn"><p><b>Past performance does not guarantee future results.</b> The record below is short and should not be used to predict future returns.</p></div>

<p>The dashboard shows two different kinds of results. They answer different questions and must not be confused.</p>

<h2>1. Model accuracy (hypothetical, not traded)</h2>
<p>The Performance tab measures whether the weekly bias pointed the right way. For each week since <b>19 October 2026</b> it compares each pair's price at the previous Friday's reference fix with the price at the end of the week, using European Central Bank daily reference rates (about 16:00 CET). It reports:</p>
<ul>
<li>how often shortlisted "trade" and "watch" pairs moved in the predicted direction, and by how many pips;</li>
<li>the same for the five strongest scores and for all 28 pairs;</li>
<li>how well the currency ranking matched the realised ranking (rank correlation);</li>
<li>a "bias-only hold" benchmark: the shortlist held all week with no technical filter.</li>
</ul>
<p>These figures are <b>hypothetical</b>. No orders, spreads, commissions, swaps or slippage are involved. Reference rates differ from any broker's prices.</p>

<h2>2. EA trade record (forward test, real fills)</h2>
<p>The public trade list and the trade record on the Performance tab show <b>every</b> trade, winning and losing, placed by the PairPulse Expert Advisor on one account:</p>
<table>
<tr><th>Account</th><td>Prop-firm account at The5ers, trading on the firm's MetaTrader 5 server. Prop-firm accounts trade firm-provided capital under the firm's rules.</td></tr>
<tr><th>Type</th><td>Automated forward test of the rules described in the <a href="methodology.html">methodology</a>, started in December 2026.</td></tr>
<tr><th>Prices</th><td>Entry and exit are the executed prices reported by the platform, so the spread and any slippage at the fill are already included in the pips shown.</td></tr>
<tr><th>Not included</th><td>Commissions and overnight swap are not in the pip figures. Account balances, money amounts and position sizes are private and not shown.</td></tr>
<tr><th>Completeness</th><td>The record is built automatically from the account's closed-trade feed. Trades are never removed. A trade is listed from the moment it opens.</td></tr>
</table>
<p>Other accounts the author runs (different brokers or test settings) are not shown publicly, so the public record is not a summary of all of the author's trading.</p>

<h2>3. How to read a win rate</h2>
<p>A high win rate over a handful of trades means very little. With a fixed reward-to-risk target, a few losses can erase several wins. Look at the number of trades, the date range and the total in pips together, never a percentage alone. See <a href="learn/past-performance-and-sample-size.html">past performance and sample size</a>.</p>

<h2>4. Risks</h2>
<ul>
<li>Forex and CFD trading on margin is high risk; you can lose more than you deposit with some brokers.</li>
<li>Results on your account will differ because of broker prices, spreads, execution speed, account size and timing.</li>
<li>The model and the EA change over time as rules are improved. Earlier results were produced by earlier versions.</li>
<li>Data errors, outages and late data can cause wrong scores or missed and unwanted trades.</li>
</ul>
<p>Read the <a href="disclaimer.html">financial disclaimer</a>. Questions: <a href="mailto:{CONTACT_EMAIL}">{CONTACT_EMAIL}</a>.</p>
""",
    },
]

# ---------------------------------------------------------------- Learn articles
ARTICLES = [
    {
        "slug": "how-to-read-the-weekly-bias",
        "title": "How to read the PairPulse weekly bias",
        "description": "A walk through the Overview screen: currency strength, pair scores, trade and watch tiers, and what the bias does and does not tell you.",
        "body": """
<p class="lede">The weekly bias answers one question: for the coming week, which currencies have the stronger fundamental tailwind, and therefore which pairs lean up or down?</p>
<h2>Start with the currencies</h2>
<p>The eight major currencies are scored and ranked. A positive strength means the combined evidence (economic data, macro narrative, positioning, news and seasonality) favours the currency; a negative strength means it works against it. The banner on the Overview shows the strongest and weakest of the week. Those two are where the largest imbalances are.</p>
<h2>Then the pairs</h2>
<p>A pair is just two currencies. Its score is the base currency's strength minus the quote currency's. EURJPY with a strong euro and a weak yen gets a large positive score and a <b>BUY</b> bias. The same logic produces <b>SELL</b> when the base is the weaker side. Scores near zero mean the two currencies are balanced, and the pair is left alone.</p>
<h2>Trade and watch tiers</h2>
<p>Only the clearest pairs are shortlisted. <b>Trade</b> pairs have the strongest scores and are eligible for entries if the chart agrees. <b>Watch</b> pairs are close behind: worth following, but they need more confirmation. Everything else is shown for context.</p>
<h2>Plan versus live</h2>
<p>The Sunday plan is frozen so it can be judged fairly. During the week the live score moves as data arrives. If a pair's live score fades or flips, the dashboard raises an alert. A bias that flips mid-week is a signal to stop looking for entries in the old direction, not to reverse blindly.</p>
<h2>What the bias is not</h2>
<ul>
<li>It is not an entry signal. A correct bias with a bad entry still loses.</li>
<li>It is not a forecast of size. A high score says the evidence is one-sided, not that the move will be large.</li>
<li>It is not advice. It is one structured view among many.</li>
</ul>
<p>Next, see <a href="how-currency-strength-is-calculated.html">how currency strength is calculated</a>.</p>
""",
    },
    {
        "slug": "what-is-d1-retracement",
        "title": "What does D1 retracement mean?",
        "description": "Daily-chart retracements explained: why trends pull back, how a retracement differs from a reversal, and why PairPulse checks the D1 before the H1.",
        "body": """
<p class="lede">"D1" is the daily chart: one candle per trading day. A <b>retracement</b> is a temporary move against the trend before the trend resumes.</p>
<h2>Why trends pull back</h2>
<p>Markets rarely move in straight lines. After a strong push, early buyers take profit, late sellers try to fade the move, and price drifts back. If the reason for the trend is still there, fresh buyers step in at better prices and the trend continues. That pause-and-resume rhythm is what traders call a retracement.</p>
<h2>Retracement or reversal?</h2>
<p>The difficulty is that every reversal starts looking like a retracement. Dow theory gives a clean test: in an uptrend, as long as price holds above the last <b>higher low</b>, the pullback is a retracement. Once that low breaks, the uptrend is in question. PairPulse marks these swing points automatically; see <a href="dow-theory-higher-lows-lower-highs.html">higher lows and lower highs</a>.</p>
<h2>Measuring depth</h2>
<p>Depth is usually measured as a percentage of the last swing, often with Fibonacci ratios. A shallow pullback means buyers are eager; a very deep one means sellers are gaining control. Most methods look for something in between. See <a href="fibonacci-retracements-explained.html">Fibonacci retracements explained</a>.</p>
<h2>Why the daily chart comes first</h2>
<p>The daily chart shows the swing that matters for a trade lasting days. If the daily trend disagrees with the weekly bias, an hourly signal in the bias direction is swimming against the bigger current. So PairPulse checks the daily structure first, and only then looks at the hourly chart for timing. On the dashboard, the D1 column tells you whether the daily trend agrees and whether price is retracing, extended or already too deep.</p>
<h2>Key takeaway</h2>
<p>A D1 retracement is an opportunity only while the daily structure holds. When it breaks, the "retracement" was a reversal, and the setup is cancelled.</p>
""",
    },
    {
        "slug": "how-currency-strength-is-calculated",
        "title": "How currency strength is calculated",
        "description": "From five factor scores to one strength number per currency, and from there to 28 pair scores.",
        "body": """
<p class="lede">Currency strength is a single number per currency that summarises five different kinds of evidence. Here is the path from raw data to that number.</p>
<h2>Step 1: score each factor</h2>
<p>For every currency, five factors are scored separately:</p>
<ul>
<li><b>Fundamentals</b>: the trend of the country's economic data over recent months.</li>
<li><b>Macro</b>: the market narrative, updated twice a day from a public market recap.</li>
<li><b>Positioning</b>: what large speculators are doing in futures (the <a href="cot-report-explained.html">COT report</a>).</li>
<li><b>News</b>: high-impact releases this week, scored by surprise against forecast.</li>
<li><b>Seasonality</b>: how the currency has tended to behave in this month historically.</li>
</ul>
<h2>Step 2: put them on one scale</h2>
<p>Factors come in different units (index points, contracts, percentages). Each is converted to the same bounded scale, so a big number in one factor cannot drown out the others just because of its units.</p>
<h2>Step 3: weight and add</h2>
<p>The scaled factors are combined with fixed weights. Slow, broad evidence (fundamentals and macro) carries most of the weight; positioning, news and seasonality adjust it. The weights were chosen by testing several mixes against past weeks and are reviewed every few weeks.</p>
<h2>Step 4: rank</h2>
<p>The eight results are ranked. Strength is relative: what matters is the gap between two currencies, not the level of either.</p>
<h2>Step 5: build pairs</h2>
<p>Pair score = base strength − quote strength. With 8 currencies there are 28 pairs. The biggest gaps become the shortlist. That is why the strongest-versus-weakest pair is so often at the top.</p>
<h2>Why combine at all?</h2>
<p>Each factor alone is noisy. Data surprises fade, positioning stays stretched for months, seasonality fails often. When several independent signals point the same way, the odds of a persistent move improve. When they disagree, the dashboard flags a divergence and the score stays small.</p>
""",
    },
    {
        "slug": "why-a-setup-shows-wait",
        "title": "Why a setup can show WAIT",
        "description": "The EA status labels explained: WAIT, SETUP, ENTRY, LATE and what has to happen before a shortlisted pair becomes a trade.",
        "body": """
<p class="lede">A strong weekly bias is necessary but not sufficient. Most of the time a shortlisted pair shows <b>WAIT</b>, because the chart has not yet offered a good place to act.</p>
<h2>The checklist behind the status</h2>
<p>Every hour, when a new hourly candle closes, the monitor runs each shortlisted pair through a short checklist:</p>
<ol>
<li>Is the weekly bias still strong enough?</li>
<li>Does the daily trend agree with the bias?</li>
<li>Has the hourly chart pulled back into the entry zone of its latest swing?</li>
<li>Has a candle <i>closed</i> back in the trend direction to confirm?</li>
<li>Do the practical guards allow a trade (not too close to the weekly close, pair not already traded too often)?</li>
</ol>
<h2>What the status lines mean</h2>
<table>
<tr><th>Status</th><th>Meaning</th></tr>
<tr><td><b>score below threshold</b></td><td>The live score has faded below the level needed for entries. The pair stays on the list but is not traded.</td></tr>
<tr><td><b>D1 against</b></td><td>The daily trend points the other way. No entries until it agrees.</td></tr>
<tr><td><b>stretched</b></td><td>Price is far from the entry zone; buying or selling here would mean chasing.</td></tr>
<tr><td><b>waiting: in zone</b></td><td>Price is in the entry zone. The model is now waiting for a confirming candle close.</td></tr>
<tr><td><b>NEW SETUP / ENTRY PENDING</b></td><td>Confirmation happened. An entry is taken at the open of the next hourly candle.</td></tr>
<tr><td><b>late</b></td><td>The pullback went too deep. The swing is at risk and the setup is skipped.</td></tr>
</table>
<h2>Why waiting is a feature</h2>
<p>Entering a good idea at a bad price is the most common way to lose with a correct bias. A pair can stay on WAIT all week and still move in the predicted direction; the model accepts missing some moves in exchange for entries with a clear stop. See <a href="pullback-vs-breakout-entries.html">pullback versus breakout entries</a>.</p>
<h2>Wick-only touches</h2>
<p>If price only spikes into the zone with a wick and the candle closes outside, the dashboard treats it as a false alarm. The candle body has to close inside.</p>
""",
    },
    {
        "slug": "full-low-trend-risk",
        "title": "Difference between FULL, LOW and TREND risk",
        "description": "What the risk band labels on PairPulse trades mean and why position size follows conviction.",
        "body": """
<p class="lede">Every trade the PairPulse EA takes carries a risk label. The label says how much of the normal risk budget the trade uses, based on how much evidence supports it.</p>
<h2>FULL band</h2>
<p>The highest-conviction setups: a strong weekly score, a daily trend that agrees, and a clean pullback entry. These use the full risk unit for the account.</p>
<h2>LOW band (shown as "Half band")</h2>
<p>Valid setups with less supporting evidence, for example a watch-tier pair, a score near the threshold, or the rarer trend-continuation trigger that enters without a pullback. They use half of the full unit. Half-size trades let the system participate without letting weaker ideas dominate the results.</p>
<h2>TREND</h2>
<p>A separate test mode used on a demo account. It enters whenever the hourly trend agrees with the weekly bias, without waiting for a pullback or the daily check. It exists to measure how much the extra filters actually help. It uses a small fixed risk and is not shown in the public trade record.</p>
<h2>Why size by conviction?</h2>
<p>If every trade risks the same, a run of marginal setups can do as much damage as the best ones can earn. Scaling size to evidence keeps the most money on the clearest ideas. It also makes the record easier to read: if half-band trades lose more often than full-band trades, the filters are doing their job.</p>
<h2>What is not shown</h2>
<p>The exact percentage behind each band, account balances and lot sizes are private. They depend on the account and change with its rules. The public record shows the band label and the result in pips. See <a href="position-sizing-and-risk-per-trade.html">position sizing and risk per trade</a>.</p>
""",
    },
    {
        "slug": "cot-report-explained",
        "title": "The COT report explained",
        "description": "What the CFTC Commitments of Traders report shows for currencies, how to read net positioning, and its limits.",
        "body": """
<p class="lede">The Commitments of Traders (COT) report is published every Friday by the U.S. Commodity Futures Trading Commission. It shows how different groups were positioned in futures markets on the previous Tuesday.</p>
<h2>Who is in it</h2>
<ul>
<li><b>Commercials</b>: businesses hedging real currency exposure. They often trade against the trend.</li>
<li><b>Non-commercials</b>: large speculators such as hedge funds and CTAs. They tend to follow trends and are the group most traders watch.</li>
<li><b>Non-reportable</b>: small traders below the reporting threshold.</li>
</ul>
<h2>Net position</h2>
<p>Net position = long contracts − short contracts. If speculators are net long the euro and adding, money is flowing into the euro. The weekly <i>change</i> in the net is often more useful than the level, because it shows the direction of new money.</p>
<h2>Extremes</h2>
<p>When positioning sits at the top or bottom of its range for months, the trade is crowded. Crowded trades can keep going, but they are vulnerable: when the news turns, everyone tries to exit at once. A common tool is a COT index, which places the current net within its range over a lookback window (0 = most bearish, 100 = most bullish).</p>
<h2>How PairPulse uses it</h2>
<p>Positioning is one of five factors. It rewards currencies where speculators are adding in the same direction, and treats extremes with caution rather than as automatic reversal signals. In internal tests, reversals from extremes added little on their own, so positioning stays a supporting factor.</p>
<h2>Limits</h2>
<ul>
<li>The data is three days old when published and covers futures only, not the much larger spot market.</li>
<li>Holiday weeks can delay it; the model then carries the previous week forward.</li>
<li>The report covers currencies against the U.S. dollar, so cross rates are derived.</li>
</ul>
""",
    },
    {
        "slug": "why-news-surprises-matter",
        "title": "Why news surprises matter more than the news",
        "description": "Actual, forecast and previous: how markets price economic releases and why only the surprise moves a currency.",
        "body": """
<p class="lede">Markets trade expectations. By the time a figure is released, the forecast is already in the price. What moves a currency is the <b>surprise</b>: the gap between actual and forecast.</p>
<h2>Actual, forecast, previous</h2>
<ul>
<li><b>Previous</b>: last period's figure, sometimes revised.</li>
<li><b>Forecast</b>: the consensus of economists before the release.</li>
<li><b>Actual</b>: the released figure.</li>
</ul>
<p>Strong data that merely matches a strong forecast often does nothing. Weak data that is less weak than feared can lift a currency.</p>
<h2>Not all surprises are equal</h2>
<p>Some indicators are noisy and miss their forecast by a wide margin every month. Others are stable and rarely miss. A 0.2 miss on a stable inflation figure can matter more than a 50,000 miss on a volatile jobs number. Measuring each surprise against how much that indicator usually misses puts them on a fair footing.</p>
<h2>Impact level</h2>
<p>Economic calendars label releases as high, medium or low impact. In PairPulse's own testing, low-impact releases produced most of the news "signals" but very little of the useful information. So the model counts only high-impact releases, and gives the biggest market movers (employment, inflation, central bank decisions) extra weight.</p>
<h2>Revisions</h2>
<p>Sometimes the previous figure is revised sharply. A good headline with a large downward revision to last month can be read as bad news overall. Always read the revision line.</p>
<h2>Timing</h2>
<p>Most of the reaction to a big surprise happens in the first hour. That is why PairPulse uses news to adjust the bias for the rest of the week rather than to chase the immediate spike.</p>
""",
    },
    {
        "slug": "currency-seasonality",
        "title": "Currency seasonality: useful or noise?",
        "description": "How monthly seasonal tendencies in FX are measured, why they exist, and why they deserve only a small weight.",
        "body": """
<p class="lede">Seasonality is the tendency of a market to behave similarly at the same time each year. In currencies the effects are real but small, and they fail often.</p>
<h2>Where seasonality comes from</h2>
<ul>
<li><b>Corporate flows</b>: year-end profit repatriation, dividend seasons, fiscal year-ends (for example Japan in March).</li>
<li><b>Portfolio rebalancing</b>: month-end and quarter-end flows.</li>
<li><b>Commodity cycles</b>: harvest and heating seasons affecting commodity currencies.</li>
<li><b>Holiday liquidity</b>: thin markets in late December and summer.</li>
</ul>
<h2>How it is measured</h2>
<p>A simple measure is the share of years in which a currency rose in a given month, over the past ten years or more. A stronger test also asks whether the average move is meaningful and whether the tendency held across different sub-periods rather than being driven by one big year.</p>
<h2>Stretch</h2>
<p>Seasonality also needs context. If a currency has already moved far in its seasonal direction this month, much of the tendency may be used up. PairPulse combines the historical tendency with how stretched the current month is.</p>
<h2>Why a small weight</h2>
<p>Ten years is only ten data points per month. A 7-out-of-10 record can happen by chance. Seasonality therefore has the smallest weight in the model: it can tip a close call, never decide one.</p>
""",
    },
    {
        "slug": "dow-theory-higher-lows-lower-highs",
        "title": "Dow theory: higher lows and lower highs",
        "description": "Reading trend with swing structure: higher highs and higher lows, lower lows and lower highs, and what a break of structure means.",
        "body": """
<p class="lede">Dow theory, developed from Charles Dow's writing over a century ago, is still the simplest objective definition of a trend.</p>
<h2>The rule</h2>
<ul>
<li><b>Uptrend</b>: each swing high is higher than the last (HH) and each swing low is higher than the last (HL).</li>
<li><b>Downtrend</b>: lower highs (LH) and lower lows (LL).</li>
<li><b>Range</b>: neither pattern.</li>
</ul>
<h2>The key level</h2>
<p>In an uptrend, the most recent higher low is the line in the sand. As long as price stays above it, the trend is intact. A close below it is a <b>break of structure</b>; the trend is in doubt. In a downtrend the mirror applies to the last lower high. On PairPulse charts this level is drawn as a grey dashed "trend fails" line.</p>
<h2>Defining a swing consistently</h2>
<p>The hard part is deciding which wiggle counts as a swing. Different rules give different answers, and a backtest is only as good as its swing definition. PairPulse uses one structure engine everywhere (dashboard charts, EA and tests) so that a swing on the chart is the same swing the EA trades.</p>
<h2>Multiple timeframes</h2>
<p>A daily uptrend can contain an hourly downtrend (a pullback). Traders who align the two, entering when the hourly turns back up inside a daily uptrend, trade with the bigger trend while using a smaller, closer stop.</p>
<h2>Rollover spikes</h2>
<p>Around the daily broker rollover, spreads widen and some brokers print false wicks. A good structure engine ignores those wicks, otherwise it marks swings that never really traded.</p>
""",
    },
    {
        "slug": "fibonacci-retracements-explained",
        "title": "Fibonacci retracements explained",
        "description": "What the 23.6, 38.2, 50 and 61.8 percent levels are, how to draw them, and how to use them without superstition.",
        "body": """
<p class="lede">Fibonacci retracement levels are horizontal lines that divide a price swing into proportions. They give a common language for "how deep is this pullback?".</p>
<h2>The usual levels</h2>
<p>The classic levels are 23.6%, 38.2%, 50% and 61.8%, sometimes with 78.6%. Apart from 50%, they come from ratios in the Fibonacci number sequence. There is nothing magical about them; they work partly because so many traders watch them.</p>
<h2>How to draw them</h2>
<p>Pick a completed swing in the trend direction. In an uptrend, draw from the swing low (0% retracement at the high, 100% at the low). A 38.2% retracement means price has given back 38.2% of that swing.</p>
<h2>Reading the depth</h2>
<ul>
<li><b>Shallow</b> (around 23.6%): strong trend, but the reward-to-risk from here is often poor.</li>
<li><b>Middle</b> (38.2% to 61.8%): the classic value area in a healthy trend.</li>
<li><b>Deep</b> (beyond 61.8%): the swing is close to failing; many traders stand aside.</li>
</ul>
<h2>Use a zone, not a line</h2>
<p>Price rarely turns at an exact level. Treat the levels as a zone and wait for the market to show it is turning, for example a candle closing back in the trend direction. On PairPulse charts the entry zone is shaded green and the swing is drawn as a gold dotted line.</p>
<h2>Always in the trend direction</h2>
<p>Fibonacci retracements are only meaningful when drawn on the swing that matches the trend you want to trade. PairPulse draws them in the direction of the weekly bias.</p>
""",
    },
    {
        "slug": "pullback-vs-breakout-entries",
        "title": "Pullback entries versus breakout entries",
        "description": "Two ways to join a trend, their trade-offs, and why PairPulse uses a pullback entry with a trend-continuation backup.",
        "body": """
<p class="lede">Once you know the direction, you still have to choose how to get in. The two classic answers are buying the pullback and buying the breakout.</p>
<h2>Pullback entries</h2>
<p>Wait for the trend to retrace, then enter as it resumes.</p>
<ul>
<li><b>Pros</b>: better price, a clear stop just beyond the swing, larger reward for the same risk.</li>
<li><b>Cons</b>: strong trends sometimes never pull back, so you miss them.</li>
</ul>
<h2>Breakout entries</h2>
<p>Enter when price breaks beyond a recent high or low in the trend direction.</p>
<ul>
<li><b>Pros</b>: you are in every strong move.</li>
<li><b>Cons</b>: worse price, wider stop, many false breakouts in ranges.</li>
</ul>
<h2>The PairPulse approach</h2>
<p>The main entry is a pullback: price returns into the retracement zone, then an hourly candle body closes back in the trend direction. Reviews of the first live weeks showed the cost of this choice: some of the best moves went in a straight line and never offered a pullback. So a second trigger was added for those cases. It waits for the hourly structure to turn in the bias direction with momentum confirming, and trades at a reduced size.</p>
<h2>Confirmation candles</h2>
<p>Whatever method you use, wait for a candle to <i>close</i>. A wick through a level shows an attempt; a close shows acceptance. Tests of entries on wick touches alone performed worse than entries on closes.</p>
""",
    },
    {
        "slug": "weekly-bias-vs-daily-trend",
        "title": "When the weekly bias and the daily trend disagree",
        "description": "Fundamentals and price do not always agree. How PairPulse handles a bias that points one way while the chart points the other.",
        "body": """
<p class="lede">Sometimes the fundamental bias says buy while the daily chart is in a clear downtrend. Which one is right?</p>
<h2>Why they diverge</h2>
<ul>
<li><b>Timing</b>: data improves before price notices, or price runs ahead of the data.</li>
<li><b>Other drivers</b>: risk sentiment, positioning squeezes or intervention can dominate for weeks.</li>
<li><b>The bias is wrong</b>: models miss things.</li>
</ul>
<h2>The PairPulse rule</h2>
<p>No trade until they agree. A bias without price confirmation is an opinion; a trend without a fundamental reason is fragile. When both line up, the odds are best. On the dashboard, pairs where the daily trend disagrees stay on WAIT and are labelled "D1 against".</p>
<h2>What the data says</h2>
<p>The Performance tab tracks a "bias-only hold" benchmark split by whether the daily trend agreed at the start of the week. Over time this shows how much value the daily filter adds. The sample is still small, so treat early numbers with care.</p>
<h2>What to watch</h2>
<p>A divergence often resolves in one of two ways: price breaks structure and turns to follow the fundamentals (the setup becomes valid), or the fundamentals deteriorate and the bias fades. Both are useful information.</p>
""",
    },
    {
        "slug": "position-sizing-and-risk-per-trade",
        "title": "Position sizing and risk per trade",
        "description": "How to size a position from your stop distance so each trade risks a fixed share of your account.",
        "body": """
<p class="lede">The most important number in trading is not the entry price. It is how much you lose if you are wrong.</p>
<h2>Risk first, size second</h2>
<p>Professional sizing works backwards:</p>
<ol>
<li>Decide the maximum share of your account you accept to lose on this trade.</li>
<li>Place the stop where the idea is proven wrong (beyond structure), not where the loss feels comfortable.</li>
<li>Calculate the position size so that hitting the stop loses exactly that amount.</li>
</ol>
<p>Position size = money at risk ÷ (stop distance in pips × pip value per lot).</p>
<h2>Why a small fixed share</h2>
<p>Losing streaks are normal. Five or six losses in a row happen to every system. If each trade risks a small share, a streak is a setback. If each trade risks a large share, a streak can end the account. Many professional traders risk around 0.5% to 2% per trade; the right number depends on your goals and the account's rules.</p>
<h2>Prop-firm rules</h2>
<p>Prop-firm accounts add daily and total loss limits. Size so that even a bad day cannot breach them.</p>
<h2>Correlation</h2>
<p>Three trades that all sell the yen are really one big yen trade. Count correlated positions together when you add up risk.</p>
<p>See also <a href="r-multiples-and-win-rate.html">R-multiples and win rate</a>.</p>
""",
    },
    {
        "slug": "r-multiples-and-win-rate",
        "title": "R-multiples and win rate",
        "description": "Measuring trades in units of risk, and why win rate means nothing without the reward-to-risk ratio.",
        "body": """
<p class="lede">R is the amount you risk on a trade. Measuring results in R makes trades of different sizes comparable.</p>
<h2>What R means</h2>
<p>If you risk 50 pips and make 50, the trade made +1R. If the stop is hit, it lost −1R. A trade that makes 100 pips on a 50-pip risk made +2R.</p>
<h2>Win rate and reward-to-risk together</h2>
<p>Expectancy per trade = (win rate × average win in R) − (loss rate × average loss in R).</p>
<table>
<tr><th>Target</th><th>Break-even win rate</th></tr>
<tr><td>1R</td><td>50%</td></tr>
<tr><td>2R</td><td>33%</td></tr>
<tr><td>3R</td><td>25%</td></tr>
</table>
<p>A 70% win rate is excellent at 1R and poor at 0.3R. Never judge a system by win rate alone.</p>
<h2>PairPulse targets</h2>
<p>PairPulse trades use a fixed reward-to-risk target, so a win and a loss are roughly equal in size. That makes the win rate easy to interpret: it needs to stay comfortably above break-even after costs.</p>
<h2>Costs</h2>
<p>Spreads, commissions and slippage reduce every win and enlarge every loss. On short-term trades they can turn a positive expectancy negative. See <a href="past-performance-and-sample-size.html">past performance and sample size</a>.</p>
""",
    },
    {
        "slug": "past-performance-and-sample-size",
        "title": "Past performance and sample size",
        "description": "Why a few winning trades prove almost nothing, how to read a track record, and what to ask before trusting one.",
        "body": """
<p class="lede">"Past performance does not guarantee future results" is printed everywhere because it is true. Here is why, in numbers.</p>
<h2>Small samples lie</h2>
<p>Flip a fair coin five times. The chance of five heads in a row is about 3%. Across many traders and many weeks, someone will see a perfect streak by pure luck. A record of 3 wins out of 3, or 5 out of 5, says almost nothing about skill.</p>
<p>As a rough guide, a system needs dozens of trades before its win rate is meaningful, and well over a hundred before you can tell a 55% system from a 45% one with confidence.</p>
<h2>Questions to ask any track record</h2>
<ul>
<li>What is the <b>date range</b>, and how many trades?</li>
<li>Is it <b>live, demo or hypothetical</b>?</li>
<li>Which <b>broker or account type</b>?</li>
<li>Are <b>all losing trades</b> shown, or only highlights?</li>
<li>Are <b>spreads, commissions, swaps and slippage</b> included?</li>
<li>Did the <b>rules change</b> during the period?</li>
</ul>
<h2>How PairPulse reports</h2>
<p>The Performance tab separates hypothetical model accuracy from the real trade record, lists every trade with its result, and states the account and date range. See <a href="../performance-methodology.html">performance methodology and risk disclosure</a>.</p>
""",
    },
    {
        "slug": "forex-sessions-and-rollover",
        "title": "Forex sessions, rollover and spreads",
        "description": "The Asian, London and New York sessions, why spreads widen at the daily rollover, and how that affects stops.",
        "body": """
<p class="lede">The forex market trades 24 hours a day from Monday morning in Asia to Friday evening in New York, but liquidity is far from even.</p>
<h2>The three sessions</h2>
<ul>
<li><b>Asia</b> (Tokyo, Sydney): quieter for most pairs, active for JPY, AUD and NZD.</li>
<li><b>London</b>: the largest session; many daily highs and lows are set here.</li>
<li><b>New York</b>: overlaps London for a few hours, the most liquid window of the day; major U.S. data lands here.</li>
</ul>
<h2>The daily rollover</h2>
<p>At 5 pm New York time, brokers roll positions to the next value date and charge or pay swap. For a short time liquidity providers step back, and spreads on less traded pairs can widen to many times their normal size. A stop that sits close to price can be hit by the spread alone, even though the market never really traded there.</p>
<h2>How PairPulse handles it</h2>
<p>The EA takes extra care with stops around the rollover on wide-spread pairs, and its structure engine ignores rollover wicks when marking swings, so a broker's spread spike is not mistaken for a real low or high.</p>
<h2>Weekends</h2>
<p>The market is closed at the weekend, but news is not. Prices can open Monday with a gap beyond a stop. That is one reason PairPulse avoids opening new trades in the last hours of the week.</p>
""",
    },
    {
        "slug": "using-the-dashboard",
        "title": "Using the PairPulse dashboard: a tab-by-tab guide",
        "description": "What each tab of the PairPulse dashboard shows, how to install it on your phone, and how live updates work.",
        "body": """
<p class="lede">The dashboard is organised in tabs. Here is what each one is for.</p>
<table>
<tr><th>Tab</th><th>What it shows</th></tr>
<tr><td><b>Overview</b></td><td>The week at a glance: strongest and weakest currencies, the shortlist, live setups, the public account's trades and alerts.</td></tr>
<tr><td><b>Currencies</b></td><td>Strength of each currency, its five factors, and how it has moved this week.</td></tr>
<tr><td><b>Factors</b></td><td>Each factor in detail: fundamentals, macro pulse, positioning, news and seasonality.</td></tr>
<tr><td><b>Pairs</b></td><td>All 28 pairs ranked by score, with bias, tier and technical status. Tap a pair for details.</td></tr>
<tr><td><b>News</b></td><td>This week's high-impact releases and how each surprise was scored.</td></tr>
<tr><td><b>History</b></td><td>Every past week's plan.</td></tr>
<tr><td><b>Performance</b></td><td>Model accuracy by week and the full public trade record.</td></tr>
<tr><td><b>Reviews</b></td><td>Ratings and comments from users.</td></tr>
<tr><td><b>About</b></td><td>Update status, install instructions and notifications.</td></tr>
</table>
<h2>Is it live?</h2>
<p>The line under the header shows when the data was last updated and whether it is <b>live</b> (updated in the last few minutes) or <b>delayed</b>. The market is closed at the weekend, so weekend data is always the Friday close plus the Sunday plan.</p>
<h2>Install it</h2>
<p><b>Android (Chrome):</b> menu → Install app. <b>iPhone (Safari):</b> Share → Add to Home Screen. <b>Windows (Chrome or Edge):</b> the install icon in the address bar. After the first visit it works offline with the last saved data.</p>
<p>New to the ideas behind the numbers? Start with <a href="how-to-read-the-weekly-bias.html">how to read the weekly bias</a>.</p>
""",
    },
    {
        "slug": "macro-narrative-and-daily-pulse",
        "title": "The macro narrative and the daily pulse",
        "description": "How the market story (rates, risk sentiment, geopolitics) moves currencies, and how PairPulse turns a daily recap into a score.",
        "body": """
<p class="lede">Economic data is slow. The market story changes every day. The macro factor captures that story.</p>
<h2>What drives the narrative</h2>
<ul>
<li><b>Interest rate expectations</b>: the single biggest driver of currencies. A central bank expected to hike supports its currency.</li>
<li><b>Risk sentiment</b>: in risk-off periods the U.S. dollar, yen and Swiss franc tend to gain; AUD and NZD tend to fall.</li>
<li><b>Commodities</b>: oil for CAD, metals and China demand for AUD, dairy for NZD.</li>
<li><b>Politics and geopolitics</b>: elections, trade disputes, conflicts.</li>
</ul>
<h2>The daily pulse</h2>
<p>Twice a day, PairPulse reads a public end-of-session market recap and notes which currencies the market treated as winners or losers and why. Each mention becomes a small positive or negative score for that currency. Over a week, a consistent story builds a clear score; mixed days cancel out.</p>
<h2>Why combine with a Sunday view</h2>
<p>The Sunday assessment sets the starting point for the week. The daily pulse lets the factor react if the story changes, for example after a surprise central bank speech, without waiting for the next weekly rebuild.</p>
<h2>Limits</h2>
<p>A recap describes what happened, not what will happen. The macro factor helps the model stay in step with the market; it does not predict turns.</p>
""",
    },
    {
        "slug": "economic-data-and-fundamentals",
        "title": "Economic data and currency fundamentals",
        "description": "Which economic indicators matter for currencies, why the trend of data beats a single release, and how surprise indices work.",
        "body": """
<p class="lede">In the long run, currencies follow the relative health of their economies and, above all, the interest rates their central banks set in response.</p>
<h2>The indicators that matter most</h2>
<ul>
<li><b>Inflation</b> (CPI, PCE): drives rate expectations directly.</li>
<li><b>Employment</b> (payrolls, unemployment, wages).</li>
<li><b>Growth</b> (GDP, retail sales, PMI surveys).</li>
<li><b>Central bank decisions and guidance.</b></li>
</ul>
<h2>Trend beats headline</h2>
<p>One release is noisy. What moves rate expectations over weeks is a <b>run</b> of data surprising in the same direction. That is why the fundamental factor tracks the direction of data across recent months and counts how many releases beat or missed, instead of reacting to each one.</p>
<h2>Surprise indices</h2>
<p>Economic surprise indices summarise whether data has been coming in above or below expectations over a rolling window. When a country's index rises, its central bank tends to sound more hawkish, which supports the currency. These indices are mean-reverting: economists adjust their forecasts, so long streaks are rare.</p>
<h2>Relative, not absolute</h2>
<p>A strong U.S. economy does not lift the dollar against a euro area economy that is improving faster. Fundamentals only matter in comparison, which is why PairPulse scores currencies relative to each other.</p>
""",
    },
    {
        "slug": "glossary",
        "title": "PairPulse glossary",
        "description": "Short definitions of the terms used on the PairPulse dashboard: bias, strength, tier, HL/LH, Fib zone, R, COT, band and more.",
        "body": """
<table>
<tr><th>Term</th><th>Meaning</th></tr>
<tr><td>Bias</td><td>The direction the weekly model favours for a pair: BUY, SELL or neutral.</td></tr>
<tr><td>Currency strength</td><td>One score per currency combining five factors. See <a href="how-currency-strength-is-calculated.html">how it is calculated</a>.</td></tr>
<tr><td>Pair score</td><td>Base currency strength minus quote currency strength.</td></tr>
<tr><td>Trade / Watch tier</td><td>Shortlist levels. Trade = eligible for entries; Watch = follow, needs more confirmation.</td></tr>
<tr><td>D1, H1</td><td>Daily chart, hourly chart.</td></tr>
<tr><td>HH, HL, LH, LL</td><td>Higher high, higher low, lower high, lower low: Dow theory swing points.</td></tr>
<tr><td>Trend fails</td><td>The swing level whose break would end the current trend.</td></tr>
<tr><td>Fib zone</td><td>The retracement area of the last swing where entries are considered.</td></tr>
<tr><td>Fib-break trigger</td><td>A candle close back in the trend direction out of the Fib zone, confirming the pullback is over.</td></tr>
<tr><td>Flip trigger</td><td>An entry when hourly structure turns in the bias direction with momentum, for trends that do not pull back.</td></tr>
<tr><td>Alligator</td><td>A trend indicator of three smoothed moving averages (jaw, teeth, lips).</td></tr>
<tr><td>waiting / in zone / late / D1 against</td><td>EA status lines. See <a href="why-a-setup-shows-wait.html">why a setup shows WAIT</a>.</td></tr>
<tr><td>FULL / Half band</td><td>Risk size labels. See <a href="full-low-trend-risk.html">FULL, LOW and TREND risk</a>.</td></tr>
<tr><td>R</td><td>One unit of risk on a trade. See <a href="r-multiples-and-win-rate.html">R-multiples</a>.</td></tr>
<tr><td>COT</td><td>CFTC Commitments of Traders report. See <a href="cot-report-explained.html">the COT report explained</a>.</td></tr>
<tr><td>Surprise</td><td>Actual minus forecast for an economic release.</td></tr>
<tr><td>Rollover</td><td>The daily 5 pm New York changeover when swaps apply and spreads widen.</td></tr>
<tr><td>EA</td><td>Expert Advisor: an automated program on MetaTrader 5.</td></tr>
<tr><td>Pip</td><td>The standard price step of a pair: 0.0001 for most, 0.01 for JPY pairs.</td></tr>
<tr><td>ρ (rho)</td><td>Rank correlation between the predicted and the realised currency ranking (+1 perfect, 0 random).</td></tr>
</table>
""",
    },
]
