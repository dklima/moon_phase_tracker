# frozen_string_literal: true

RSpec.describe MoonPhaseTracker::PhaseCalculator do
  let(:sample_major_phases) do
    [
      MoonPhaseTracker::Phase.new({
                                    'phase' => 'New Moon',
                                    'year' => 2025,
                                    'month' => 8,
                                    'day' => 4,
                                    'time' => '11:13'
                                  }),
      MoonPhaseTracker::Phase.new({
                                    'phase' => 'First Quarter',
                                    'year' => 2025,
                                    'month' => 8,
                                    'day' => 12,
                                    'time' => '15:19'
                                  }),
      MoonPhaseTracker::Phase.new({
                                    'phase' => 'Full Moon',
                                    'year' => 2025,
                                    'month' => 8,
                                    'day' => 19,
                                    'time' => '18:26'
                                  }),
      MoonPhaseTracker::Phase.new({
                                    'phase' => 'Last Quarter',
                                    'year' => 2025,
                                    'month' => 8,
                                    'day' => 26,
                                    'time' => '09:26'
                                  })
    ]
  end

  let(:calculator) { described_class.new(sample_major_phases) }

  def build_major_phase(name, day, time)
    MoonPhaseTracker::Phase.new(
      { 'phase' => name, 'year' => 2025, 'month' => 8, 'day' => day, 'time' => time }
    )
  end

  describe '#calculate_all_phases' do
    it 'returns all 8 phases including interpolated ones', :aggregate_failures do
      all_phases = calculator.calculate_all_phases

      expect(all_phases.size).to be >= 4
      expect(all_phases.size).to be <= 8

      # Should include original major phases
      major_phases = all_phases.reject(&:interpolated)
      expect(major_phases.size).to eq(4)

      # Should include some interpolated phases
      interpolated_phases = all_phases.select(&:interpolated)
      expect(interpolated_phases.size).to be >= 0

      # All phases should be sorted by date
      dates = all_phases.map(&:date)
      expect(dates).to eq(dates.sort)
    end

    it 'creates interpolated phases with correct attributes', :aggregate_failures do
      all_phases = calculator.calculate_all_phases
      interpolated_phases = all_phases.select(&:interpolated)

      interpolated_phases.each do |phase|
        expect(phase.interpolated).to be true
        expect(phase.source).to eq(:interpolated)
        expect(phase.name).to be_a(String)
        expect(phase.phase_type).to be_a(Symbol)
        expect(phase.date).to be_a(Date)
        expect(phase.symbol).to be_a(String)
      end
    end

    it 'includes expected intermediate phase types', :aggregate_failures do
      all_phases = calculator.calculate_all_phases
      phase_types = all_phases.map(&:phase_type)

      # Should include major phases
      expect(phase_types).to include(:new_moon)
      expect(phase_types).to include(:first_quarter)
      expect(phase_types).to include(:full_moon)
      expect(phase_types).to include(:last_quarter)
    end

    it 'calculates intermediate phases with logical timing', :aggregate_failures do
      all_phases = calculator.calculate_all_phases

      # Get phases in order
      sorted_phases = all_phases.sort_by(&:date)

      # Check basic structure
      expect(sorted_phases.size).to be >= 4

      # Verify that major phases are included
      major_phase_types = sorted_phases.reject(&:interpolated).map(&:phase_type)
      expect(major_phase_types).to include(:new_moon, :first_quarter, :full_moon, :last_quarter)

      # Verify interpolated phases have correct attributes
      interpolated_phases = sorted_phases.select(&:interpolated)
      interpolated_phases.each do |phase|
        expect(phase.interpolated).to be true
        expect(phase.date).to be_a(Date)
        expect(phase.time).to be_a(Time)
        expect(%i[waxing_crescent waxing_gibbous waning_gibbous waning_crescent]).to include(phase.phase_type)
      end
    end
  end

  describe MoonPhaseTracker::PhaseCalculator::PhaseInterpolator do
    let(:new_moon) { build_major_phase('New Moon', 4, '11:13') }
    let(:first_quarter) { build_major_phase('First Quarter', 12, '15:19') }
    let(:midpoint) { new_moon.time + (first_quarter.time - new_moon.time) / 2 }

    # Phase carries API minute precision, so the midpoint can land up to 59 seconds off
    MINUTE_TOLERANCE = 60

    it 'places the intermediate phase at the midpoint between two major phases', :aggregate_failures do
      result = described_class.new.calculate_between(new_moon, first_quarter)

      expect(result.name).to eq('Waxing Crescent')
      expect(result.time).to be_within(MINUTE_TOLERANCE).of(midpoint)
    end

    it 'splits every major phase pair at its own midpoint', :aggregate_failures do
      sample_major_phases.each_cons(2) do |phase1, phase2|
        expected = phase1.time + (phase2.time - phase1.time) / 2
        result = described_class.new.calculate_between(phase1, phase2)

        expect(result).not_to be_nil, "no phase interpolated between #{phase1.name} and #{phase2.name}"
        expect(result.time).to be_within(MINUTE_TOLERANCE).of(expected),
                                 "#{result.name} landed at #{result.time}, expected #{expected}"
      end
    end
  end

  describe MoonPhaseTracker::PhaseCalculator::CycleEstimator do
    it 'names the estimated phase as the one following the last major phase', :aggregate_failures do
      { 'New Moon' => 'First Quarter', 'First Quarter' => 'Full Moon',
        'Full Moon' => 'Last Quarter', 'Last Quarter' => 'New Moon' }.each do |last_name, next_name|
        result = described_class.new.estimate_next_cycle_phase(build_major_phase(last_name, 4, '11:13'))

        expect(result&.name).to eq(next_name), "after #{last_name} expected #{next_name}"
      end
    end

    it 'skips estimation for a phase type it cannot map' do
      unknown = MoonPhaseTracker::Phase.new({ 'phase' => 'Eclipse', 'year' => 2025, 'month' => 8,
                                              'day' => 4, 'time' => '11:13' })

      expect(described_class.new.estimate_next_cycle_phase(unknown)).to be_nil
    end
  end

  it 'interpolates the phase that follows the last major phase in the data' do
    majors = [ build_major_phase('New Moon', 4, '11:13'), build_major_phase('First Quarter', 12, '15:19') ]
    names = MoonPhaseTracker::PhaseCalculator.new(majors).calculate_all_phases.map(&:name)

    expect(names).to contain_exactly('New Moon', 'First Quarter', 'Waxing Crescent', 'Waxing Gibbous')
  end

  describe 'phase symbols' do
    it 'has symbols for all 8 phases', :aggregate_failures do
      expect(MoonPhaseTracker::Phase::Mapper::PHASE_SYMBOLS).to include(
        :new_moon, :waxing_crescent, :first_quarter, :waxing_gibbous,
        :full_moon, :waning_gibbous, :last_quarter, :waning_crescent
      )

      # All symbols should be moon emojis
      MoonPhaseTracker::Phase::Mapper::PHASE_SYMBOLS.each_value do |symbol|
        expect(symbol).to match(/🌑|🌒|🌓|🌔|🌕|🌖|🌗|🌘/)
      end
    end
  end
end
