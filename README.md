# Steel plant electricity demand

How long would a plant need to manage its load to stay under 500 kW?

At a South Korean steel plant, demand exceeded this hypothetical threshold for 69.25 hours in 2018. Of the 237 events, **212 lasted a single 15-minute interval**. The longest ran from 10:00 to noon on 18 January. A typical short spike and a two-hour run call for different operational reviews.

![Steel plant demand dashboard](preview.png)

## Explore

Open **dashboard.html** in a browser. It works offline. Choose a month, day type and threshold, then download the matching events. The hour chart compares average power with the highest quarter-hour average observed in each hour.

Extract **steel.sqlite.zip** and open **steel.sqlite** in a SQLite editor and run statements from [analysis.sql](sql/analysis.sql). Start with question 07 for the threshold comparison and 08 for individual events. [model.sql](sql/model.sql) contains the time correction, joins and window functions that group adjacent intervals. The [results](results/) folder contains CSV exports and nine checks.

## Where to look first

- Check operating logs for 11:00–12:00. This hour had 38 of the 277 intervals above 500 kW, the most of any hour. The data cannot identify the equipment involved.
- Use measured demand for this review. Of the 277 readings, 150 were labelled Medium or Light. The year's highest reading, 628.72 kW, carried a Medium label.
- Compare the five hypothetical thresholds from 400 to 600 kW. At 500 kW, 2,187.84 kWh would have to move or be curtailed to remove the excess from these intervals. Moving demand can create peaks elsewhere. Production, tariffs and equipment constraints are unavailable, so these figures do not establish feasible savings.

## Method and source

The original file lists 96 readings per day, starting at 00:15 and ending at 00:00 on the same date. I treated each stamp as an interval end, assigned midnight to the end of that day and displayed the start time. Quarter-hour kWh divided by 0.25 hours gives mean kW. Instantaneous peaks are unknown. An event continues while consecutive readings strictly exceed the selected threshold. Load factor is average demand divided by peak demand.

To rebuild, close the database and run `python build.py` from this folder with Python 3.10+ and SQLite 3.35+. No additional packages are needed. The script reads the unchanged CSV, builds the SQL model, runs the checks, exports the answers and embeds the dashboard data in an offline page.

V E, S., Shin, C., & Cho, Y. (2021). [Steel Industry Energy Consumption](https://doi.org/10.24432/C52G8C). UCI Machine Learning Repository. [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). [Original download](https://archive.ics.uci.edu/static/public/851/steel+industry+energy+consumption.zip).
