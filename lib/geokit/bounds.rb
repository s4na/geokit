module Geokit
  # Bounds represents a rectangular bounds, defined by the SW and NE corners
  class Bounds
    # sw and ne are LatLng objects
    attr_accessor :sw, :ne

    # provide sw and ne to instantiate a new Bounds instance
    def initialize(sw, ne)
      unless sw.is_a?(Geokit::LatLng) && ne.is_a?(Geokit::LatLng)
        raise ArgumentError
      end
      @sw, @ne = sw, ne
    end

    # returns the a single point which is the center of the rectangular bounds
    def center
      @sw.midpoint_to(@ne)
    end

    # a simple string representation:sw,ne
    def to_s
      "#{@sw},#{@ne}"
    end

    # a two-element array of two-element arrays: sw,ne
    def to_a
      [@sw.to_a, @ne.to_a]
    end

    # Returns true if the bounds contain the passed point.
    # allows for bounds which cross the meridian
    def contains?(point)
      point = Geokit::LatLng.normalize(point)
      res = point.lat > @sw.lat && point.lat < @ne.lat
      if crosses_meridian?
        res &= point.lng < @ne.lng || point.lng > @sw.lng
      elsif @sw.lng == -180 && @ne.lng == 180
        # At a pole the latitude cannot be extended beyond the point.
        res ||= point.lat.abs == 90 && point.lat.between?(@sw.lat, @ne.lat)
        res &= point.lng.between?(@sw.lng, @ne.lng)
      else
        res &= point.lng < @ne.lng && point.lng > @sw.lng
      end
      res
    end

    # returns true if the bounds crosses the international dateline
    def crosses_meridian?
      @sw.lng > @ne.lng
    end

    # Returns true if the candidate object is logically equal. Logical
    # equivalence is true if the lat and lng attributes are the same for both
    # objects.
    def ==(other)
      return false unless other.is_a?(Bounds)
      sw == other.sw && ne == other.ne
    end

    # Equivalent to Google Maps API's .toSpan() method on GLatLng's.
    #
    # Returns a LatLng object, whose coordinates represent the size of a
    # rectangle defined by these bounds.
    def to_span
      lat_span = @ne.lat - @sw.lat
      lng_span = crosses_meridian? ? 360 + @ne.lng - @sw.lng : @ne.lng - @sw.lng
      Geokit::LatLng.new(lat_span.abs, lng_span.abs)
    end

    class <<self
      # Returns the bounding box of a circle, using the same units and
      # distance formula as LatLng.distance_between.
      def from_point_and_radius(point, radius, options = {})
        point = LatLng.normalize(point)
        units = LatLng.get_units!(options)
        lat, lng = point.lat.to_f, point.lng.to_f
        radius = radius.to_f
        return new(LatLng.new(lat, lng), LatLng.new(lat, lng)) if radius.zero?

        # Pad the search radius by one full turn times machine epsilon
        # (about 9 nm) to allow for rounding at strict boundaries.
        earth_radius = LatLng.units_sphere_multiplier(units)
        radius += 2 * Math::PI * earth_radius * Float::EPSILON if radius.positive?

        if (options[:formula] || Geokit.default_formula) == :flat
          # Flat distance uses coordinate differences without wrapping at the date line.
          lat_delta = radius / LatLng.units_per_latitude_degree(units)
          lng_delta = radius / LatLng.units_per_longitude_degree(lat, units)
          return new(LatLng.new(lat - lat_delta, lng - lng_delta),
                     LatLng.new(lat + lat_delta, lng + lng_delta))
        end

        angular_radius = radius / earth_radius
        lat_delta = LatLng.rad2deg(angular_radius)
        south = [lat - lat_delta, -90].max
        north = [lat + lat_delta, 90].min
        west, east = spherical_longitude_bounds(lng, angular_radius, south, north)
        new(LatLng.new(south, west), LatLng.new(north, east))
      end

      # Takes two main combinations of arguments to create a bounds:
      # point,point   (this is the only one which takes two arguments
      # [point,point]
      # . . . where a point is anything LatLng#normalize can handle
      #       (which is quite a lot)
      #
      # NOTE: everything combination is assumed to pass points in the order
      # sw, ne
      def normalize(thing, other = nil)
        # maybe this will be simple -- an actual bounds object is passed, and
        # we can all go home
        return thing if thing.is_a? Bounds

        # no? OK, if there's no "other," the thing better be a two-element array
        thing, other = thing if !other && thing.is_a?(Array) && thing.size == 2

        # Now that we're set with a thing and another thing, let LatLng do the
        # heavy lifting.
        # Exceptions may be thrown
        thing_ll = Geokit::LatLng.normalize(thing)
        other_ll = Geokit::LatLng.normalize(other)
        Bounds.new(thing_ll, other_ll)
      end

      private

      def spherical_longitude_bounds(lng, angular_radius, south, north)
        return [-180, 180] if south == -90 || north == 90

        # At the tangent meridian, sin(delta) = sin(radius) / cos(latitude).
        # atan2 avoids losing precision when this ratio is close to 1.
        cos_product = Math.cos(LatLng.deg2rad(south)) * Math.cos(LatLng.deg2rad(north))
        delta = LatLng.rad2deg(Math.atan2(Math.sin(angular_radius), Math.sqrt(cos_product)))
        # Allow for rounding both the longitude difference and the strict bounds before wrapping.
        delta += 360 * Float::EPSILON
        west, east = lng - delta, lng + delta
        west += 360 if west < -180
        east -= 360 if east > 180
        [west, east]
      end
    end
  end
end
