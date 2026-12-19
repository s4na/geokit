require File.join(File.dirname(__FILE__), 'helper')

class BoundsTest < Test::Unit::TestCase #:nodoc: all
  def setup
    # This is the area in Texas
    @sw = Geokit::LatLng.new(32.91663, -96.982841)
    @ne = Geokit::LatLng.new(32.96302, -96.919495)
    @bounds = Geokit::Bounds.new(@sw, @ne)
    @loc_a = Geokit::LatLng.new(32.918593, -96.958444) # inside bounds
    @loc_b = Geokit::LatLng.new(32.914144, -96.958444) # outside bouds

    # this is a cross-meridan area
    @cross_meridian = Geokit::Bounds.normalize([30, 170], [40, -170])
    @inside_cm = Geokit::LatLng.new(35, 175)
    @inside_cm_2 = Geokit::LatLng.new(35, -175)
    @east_of_cm = Geokit::LatLng.new(35, -165)
    @west_of_cm = Geokit::LatLng.new(35, 165)
  end

  def test_equality
    assert_equal Geokit::Bounds.new(@sw, @ne), Geokit::Bounds.new(@sw, @ne)
  end

  def test_normalize
    res = Geokit::Bounds.normalize(@sw, @ne)
    assert_equal res, Geokit::Bounds.new(@sw, @ne)
    res = Geokit::Bounds.normalize([@sw, @ne])
    assert_equal res, Geokit::Bounds.new(@sw, @ne)
    res = Geokit::Bounds.normalize([@sw.lat, @sw.lng], [@ne.lat, @ne.lng])
    assert_equal res, Geokit::Bounds.new(@sw, @ne)
    res = Geokit::Bounds.normalize([[@sw.lat, @sw.lng], [@ne.lat, @ne.lng]])
    assert_equal res, Geokit::Bounds.new(@sw, @ne)
  end

  def test_point_inside_bounds
    assert @bounds.contains?(@loc_a)
  end

  def test_point_outside_bounds
    assert !@bounds.contains?(@loc_b)
  end

  def test_partial_longitude_range_excludes_its_edges
    bounds = Geokit::Bounds.normalize([10, 170], [20, 180])
    assert_false bounds.contains?([15, 170])
    assert_false bounds.contains?([15, 180])
  end

  def test_point_inside_bounds_cross_meridian
    assert @cross_meridian.contains?(@inside_cm)
    assert @cross_meridian.contains?(@inside_cm_2)
  end

  def test_point_outside_bounds_cross_meridian
    assert !@cross_meridian.contains?(@east_of_cm)
    assert !@cross_meridian.contains?(@west_of_cm)
  end

  def test_center
    assert_in_delta 32.939828, @bounds.center.lat, 0.00005
    assert_in_delta(-96.9511763, @bounds.center.lng, 0.00005)
  end

  def test_center_cross_meridian
    assert_in_delta 35.41160, @cross_meridian.center.lat, 0.00005
    assert_in_delta 179.38112, @cross_meridian.center.lng, 0.00005
  end

  def test_creation_from_circle
    bounds = Geokit::Bounds.from_point_and_radius([32.939829, -96.951176], 2.5)
    inside = Geokit::LatLng.new 32.9695270000, -96.9901590000
    outside = Geokit::LatLng.new 32.8951550000, -96.9584440000
    assert bounds.contains?(inside)
    assert !bounds.contains?(outside)
  end

  def test_circle_extends_past_the_due_east_endpoint
    center = Geokit::LatLng.new(35, 139)
    inside = Geokit::LatLng.new(35.004933, 140.096864)
    assert_operator center.distance_to(inside, units: :kms), :<, 100

    bounds = Geokit::Bounds.from_point_and_radius(center, 100, units: :kms)
    assert bounds.contains?(inside)
    assert_false bounds.contains?([35, 140.1])
  end

  def test_flat_circle_uses_the_same_scale_as_flat_distance
    center = Geokit::LatLng.new(35, 139)
    inside = Geokit::LatLng.new(35.044948, 139)
    options = {units: :kms, formula: :flat}
    assert_operator center.distance_to(inside, options), :<, 5

    bounds = Geokit::Bounds.from_point_and_radius(center, 5, options)
    assert bounds.contains?(inside)
  end

  def test_circle_crossing_the_date_line_in_either_direction
    [179.99, -179.99].each do |lng|
      bounds = Geokit::Bounds.from_point_and_radius([0, lng], 5, units: :kms)
      assert bounds.crosses_meridian?
      assert bounds.contains?([0, -lng])
      assert_false bounds.contains?([0, 0])
    end
  end

  def test_rounding_at_the_date_line_keeps_points_just_inside_the_radius
    cases = [
      [[0, 173.134], [0, -100], :kms],
      [[0, -173.134], [0, 100], :kms],
      [[0.2524767632504319, 155], [7.58602615758592, -116.89611043226179], :nms]
    ]
    cases.each do |center, point, units|
      radius = Geokit::LatLng.distance_between(center, point, units: units).next_float
      bounds = Geokit::Bounds.from_point_and_radius(center, radius, units: units)

      assert bounds.contains?(point), "Expected #{bounds} to contain #{point}"
    end
  end

  def test_flat_circle_uses_unwrapped_longitude_differences
    [180, -180].each do |lng|
      bounds = Geokit::Bounds.from_point_and_radius([0, lng], 5, units: :kms, formula: :flat)
      assert bounds.contains?([0, lng])
      assert_false bounds.contains?([0, -lng])
    end
  end

  def test_circle_reaching_a_pole_spans_all_longitudes
    bounds = Geokit::Bounds.from_point_and_radius([89.9, 0], 25, units: :kms)
    assert bounds.contains?([89.9, 160])
    assert_equal 90, bounds.ne.lat
    assert_equal 360, bounds.to_span.lng
  end

  def test_circle_reaching_a_pole_includes_both_date_line_longitudes
    center = [89.9, 180]
    bounds = Geokit::Bounds.from_point_and_radius(center, 15, units: :kms)
    assert bounds.contains?(center)
    assert bounds.contains?([89.9, -180])
    assert_false bounds.contains?([89, 180])
  end

  def test_circle_includes_the_pole_it_reaches
    [[89.9, 90], [-89.9, -90]].each do |lat, pole|
      bounds = Geokit::Bounds.from_point_and_radius([lat, 0], 15, units: :kms)
      assert bounds.contains?([pole, 180])
      assert_false bounds.contains?([-pole, 0])
    end
  end

  def test_circle_contains_its_eastern_limit_after_rounding
    bounds = Geokit::Bounds.from_point_and_radius([0, 0], 10, units: :kms)
    assert bounds.contains?([0, 0.08985074757836606])
    assert_false bounds.contains?([0, 0.09])
  end

  def test_equatorial_circle_just_short_of_a_pole
    radius = Math::PI * Geokit::LatLng.units_sphere_multiplier(:kms) / 2 - 0.001
    bounds = Geokit::Bounds.from_point_and_radius([0, 0], radius, units: :kms)
    assert bounds.contains?([0, 89.9999910104327])
    assert_false bounds.contains?([0, 90])
  end

  def test_positive_radius_smaller_than_coordinate_precision_includes_center
    %i[sphere flat].each do |formula|
      center = [35, 139]
      bounds = Geokit::Bounds.from_point_and_radius(center, 1e-14, units: :kms, formula: formula)
      assert bounds.contains?(center)
    end
  end

  def test_zero_radius_preserves_the_center
    [[45, 180], [90, 45]].each do |center|
      bounds = Geokit::Bounds.from_point_and_radius(center, 0)
      assert_equal [center, center], bounds.to_a
      assert_false bounds.contains?(center)
    end
  end

  def test_bounds_to_span
    sw = Geokit::LatLng.new(32, -96)
    ne = Geokit::LatLng.new(40, -70)
    bounds = Geokit::Bounds.new(sw, ne)

    assert_equal Geokit::LatLng.new(8, 26), bounds.to_span
  end

  def test_bounds_to_span_with_bounds_crossing_prime_meridian
    sw = Geokit::LatLng.new(20, -70)
    ne = Geokit::LatLng.new(40, 100)
    bounds = Geokit::Bounds.new(sw, ne)

    assert_equal Geokit::LatLng.new(20, 170), bounds.to_span
  end

  def test_bounds_to_span_with_bounds_crossing_dateline
    sw = Geokit::LatLng.new(20, 100)
    ne = Geokit::LatLng.new(40, -70)
    bounds = Geokit::Bounds.new(sw, ne)

    assert_equal Geokit::LatLng.new(20, 190), bounds.to_span
  end
end
