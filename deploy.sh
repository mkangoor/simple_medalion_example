#!/bin/bash

# formatting for logs
log() {
  echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" >&2
}

# install once if needed
# assumtion: the user has homebrew installed
if ! command -v duckdb >/dev/null 2>&1; then
  log "Installing DuckDB..."
  brew install duckdb
  log "Done!"
fi
log "DuckDB is installed!"

# for output to be exported to .csv file
log "Creating output directory"
mkdir -p ./output

# run pipeline & perform prompt sanity check & export results
log "Running models"
log "Quick look at available tables:"
duckdb -init ./models/run_all.sql \
   -c "select table_schema, table_name from information_schema.tables order by 1,2;" \
   -c "copy gold.dc_kpi to './output/kpi_performance.csv' (HEADER, DELIMITER ',');" 
