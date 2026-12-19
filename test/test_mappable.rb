require File.join(File.dirname(__FILE__), 'helper')

# Test distances from http://www.csgnetwork.com/degreelenllavcalc.html
class MappableTest < Test::Unit::TestCase #:nodoc: all
  class TestMappable
    include Geokit::Mappable
  end

  def test_spherical_distance_between_identical_points
    error_case = 0.49 * 180
    from = Geokit::LatLng.new(error_case, error_case)
    to   = Geokit::LatLng.new(error_case, error_case)
    assert_equal 0.0, Geokit::LatLng.distance_between_sphere(from, to, :kms)
  end

  def test_antipodal_distance_is_half_the_circumference
    radius = Geokit::LatLng.units_sphere_multiplier(:kms)
    distance = Geokit::LatLng.distance_between([2.5, 0], [-2.5, 180], units: :kms)
    assert_in_delta Math::PI * radius, distance, 0.001
  end

  def test_spherical_distance_between_nearby_points
    distance = Geokit::LatLng.distance_between([0, 0], [0, 1e-8], units: :meters)
    assert_in_delta 0.001113, distance, 0.000001
  end

  def test_equivalent_coordinates_have_zero_distance
    assert_equal 0.0, Geokit::LatLng.distance_between([0, -180], [0, 180])
    assert_equal 0.0, Geokit::LatLng.distance_between([90, 0], [90, 180])
  end

  def test_spherical_distance_with_string_coordinates
    point = Geokit::LatLng.new
    point.latitude = '35.0'
    point.longitude = '139.0'
    assert_equal Geokit::LatLng.distance_between([35, 139], [36, 140]), point.distance_to([36, 140])
  end

  def test_nearly_antipodal_distance_cannot_be_less_than_the_latitude_difference
    lat = 89.9999993
    minimum = Geokit::LatLng.deg2rad(2 * lat) * Geokit::LatLng.units_sphere_multiplier(:kms)
    distance = Geokit::LatLng.distance_between([lat, 0], [-lat, 1], units: :kms)
    assert_operator distance, :>=, minimum
  end

  def test_nearly_antipodal_distance_on_the_same_meridian
    lat = 89.9999994
    expected = Geokit::LatLng.deg2rad(2 * lat) * Geokit::LatLng.units_sphere_multiplier(:kms)
    distance = Geokit::LatLng.distance_between([lat, 0], [-lat, 0], units: :kms)
    assert_in_delta expected, distance, 0.000001
  end

  def test_units_sphere_multiplier
    delta = 0.001
    assert_in_delta 3963.190, TestMappable.units_sphere_multiplier(:miles), delta
    assert_in_delta 6376.773, TestMappable.units_sphere_multiplier(:kms), delta
    assert_in_delta 3443.918, TestMappable.units_sphere_multiplier(:nms), delta
  end

  def test_units_per_latitude_degree
    delta = 0.00001
    assert_in_delta  69.10000, TestMappable.units_per_latitude_degree(:miles), delta
    assert_in_delta 111.18190, TestMappable.units_per_latitude_degree(:kms), delta
    assert_in_delta  60.04625, TestMappable.units_per_latitude_degree(:nms), delta
  end

  def test_units_per_longitude_degree_miles
    delta = 0.2
    assert_in_delta 69.170565, TestMappable.units_per_longitude_degree(0, :miles), delta
    assert_in_delta 66.828621, TestMappable.units_per_longitude_degree(15, :miles), delta
    assert_in_delta 59.953655, TestMappable.units_per_longitude_degree(30, :miles), delta
    assert_in_delta 48.993036, TestMappable.units_per_longitude_degree(45, :miles), delta
    assert_in_delta 34.672430, TestMappable.units_per_longitude_degree(60, :miles), delta
    assert_in_delta 17.958830, TestMappable.units_per_longitude_degree(75, :miles), delta
    assert_in_delta  0.000000, TestMappable.units_per_longitude_degree(90, :miles), delta
  end

  def test_units_per_longitude_degree_kms
    delta = 0.2
    assert_in_delta 111.319458, TestMappable.units_per_longitude_degree(0, :kms), delta
    assert_in_delta 107.550455, TestMappable.units_per_longitude_degree(15, :kms), delta
    assert_in_delta  96.486248, TestMappable.units_per_longitude_degree(30, :kms), delta
    assert_in_delta  78.846806, TestMappable.units_per_longitude_degree(45, :kms), delta
    assert_in_delta  55.799979, TestMappable.units_per_longitude_degree(60, :kms), delta
    assert_in_delta  28.901993, TestMappable.units_per_longitude_degree(75, :kms), delta
    assert_in_delta   0.000000, TestMappable.units_per_longitude_degree(90, :kms), delta
  end

  def test_units_per_longitude_degree_nms
    delta = 0.2
    assert_in_delta 60.107578, TestMappable.units_per_longitude_degree(0, :nms), delta
    assert_in_delta 42.573784, TestMappable.units_per_longitude_degree(45, :nms), delta
    assert_in_delta  0.000000, TestMappable.units_per_longitude_degree(90, :nms), delta
  end

  def test_get_units
    units = TestMappable.get_units!
    assert_equal Geokit.default_units, units

    units = TestMappable.get_units!(units: :miles)
    assert_equal :miles, units

    exception = assert_raise(ArgumentError) do
      TestMappable.get_units!(units: :feet)
    end
    assert_equal 'feet is an unsupported unit of length.', exception.message
  end
end
