# frozen_string_literal: true

module MoonPhaseTracker
  module Validators
    MAX_PHASES_PER_REQUEST = 99
    PHASES_PER_CYCLE = 4

    private

    def validate_year!(year)
      current_year = Date.today.year
      valid_range = (1700..current_year + 10)

      return if year.is_a?(Integer) && valid_range.cover?(year)

      raise InvalidDateError, "Year must be between #{valid_range.min} and #{valid_range.max}"
    end

    def validate_month!(year, month)
      validate_year!(year)

      return if month.is_a?(Integer) && (1..12).cover?(month)

      raise InvalidDateError, "Month must be between 1 and 12"
    end

    def validate_num_phases!(num_phases)
      valid_range = (1..MAX_PHASES_PER_REQUEST)

      return if num_phases.is_a?(Integer) && valid_range.cover?(num_phases)

      raise InvalidDateError, "Number of phases must be between #{valid_range.min} and #{valid_range.max}"
    end

    def validate_num_cycles!(num_cycles)
      valid_range = (1..MAX_PHASES_PER_REQUEST / PHASES_PER_CYCLE)

      return if num_cycles.is_a?(Integer) && valid_range.cover?(num_cycles)

      raise InvalidDateError, "Number of cycles must be between #{valid_range.min} and #{valid_range.max}"
    end

    def validate_date_format!(date)
      return if date.match?(/^\d{4}-\d{1,2}-\d{1,2}$/)

      raise InvalidDateError, "Date must be in YYYY-MM-DD format"
    end
  end
end
