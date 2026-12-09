# Tests for print_prep/tagger.rb against a tiny stand-in for the SketchUp API.
# Run with plain Ruby (no SketchUp needed):  ruby tests/test_tagger.rb

require 'minitest/autorun'

module Sketchup
  class Layers
    def initialize; @h = {}; end
    def [](n); @h[n]; end
    def add(n); @h[n] ||= Layer.new(n); end
    def names; @h.keys; end
  end
  Layer = Struct.new(:name)
  class Definitions
    def initialize; @names = []; end
    def register(d); @names << d; end
    def unique_name(base)
      taken = @names.map(&:name)
      return base unless taken.include?(base)
      i = 1
      i += 1 while taken.include?("#{base}##{i}")
      "#{base}##{i}"
    end
  end
  class Model
    attr_reader :layers, :definitions, :ops
    def initialize; @layers = Layers.new; @definitions = Definitions.new; @ops = []; end
    def start_operation(n, _d); @ops << [:start, n]; end
    def commit_operation; @ops << [:commit]; end
    def abort_operation; @ops << [:abort]; end
  end
  class ComponentDefinition
    attr_accessor :name
    attr_reader :entities, :model
    def initialize(model, name); @model = model; @name = name; @entities = []; model.definitions.register(self); end
  end
  class Instance
    attr_accessor :name, :layer
    attr_reader :definition
    def initialize(defn, name = ''); @definition = defn; @name = name; @layer = nil; end
  end
  class Group < Instance; end
  class ComponentInstance < Instance; end
end

require_relative '../print_prep/tagger'
T = BrunoTools::PrintPrep::Tagger

class TaggerTest < Minitest::Test
  def setup
    @m = Sketchup::Model.new
  end

  def group(name, children = [])
    d = Sketchup::ComponentDefinition.new(@m, 'Group#1')
    d.entities.concat(children)
    Sketchup::Group.new(d, name)
  end

  def test_nested_floor_and_side_tags
    left  = group('Ground floor - left [tag: A - left]')
    right = group('Ground floor - right [tag: B - right]')
    floor = group('1. ground floor [tag: 1. ground floor]', [left, right])
    root  = group('Rancho El Milagro', [floor])
    r = T.apply(@m, [root])
    assert_equal 3, r[:groups]
    assert_equal '1. ground floor', floor.layer.name
    assert_equal 'A - left', left.layer.name
    assert_equal 'B - right', right.layer.name
    assert_nil root.layer
    assert_equal 'Ground floor - left', left.name
    assert_equal '1. ground floor', floor.name
    assert_equal [[:start, 'Tags from names'], [:commit]], @m.ops
  end

  def test_existing_tag_is_reused_not_duplicated
    @m.layers.add('3. roof')
    a = group('Roof - left [tag: 3. roof]')
    b = group('Roof - right [TAG = 3. roof ]')
    r = T.apply(@m, [a, b])
    assert_same @m.layers['3. roof'], a.layer
    assert_same a.layer, b.layer
    assert_empty r[:created]
    assert_equal ['3. roof'], r[:tags]
  end

  def test_tag_on_shared_definition_applies_to_every_instance
    d = Sketchup::ComponentDefinition.new(@m, 'Base - left [tag: 0. base]')
    i1 = Sketchup::ComponentInstance.new(d)
    i2 = Sketchup::ComponentInstance.new(d)
    r = T.apply(@m, [i1, i2])
    assert_equal 2, r[:groups]
    assert_equal '0. base', i1.layer.name
    assert_equal '0. base', i2.layer.name
    assert_equal 'Base - left', d.name
  end

  def test_space_free_form_from_collada_import
    left  = group('Ground_floor_-_left__tag__A_-_left')
    d     = Sketchup::ComponentDefinition.new(@m, '1._ground_floor__tag__1._ground_floor')
    d.entities << left
    floor = Sketchup::ComponentInstance.new(d, '1._ground_floor__tag__1._ground_floor')
    r = T.apply(@m, [floor])
    assert_equal 2, r[:groups]
    assert_equal '1. ground floor', floor.layer.name
    assert_equal '1. ground floor', floor.name
    assert_equal '1. ground floor', d.name
    assert_equal 'A - left', left.layer.name
    assert_equal 'Ground floor - left', left.name
  end

  def test_names_without_tag_are_untouched
    g = group('Walls [tagged later]')
    r = T.apply(@m, [g])
    assert_equal 0, r[:groups]
    assert_equal 'Walls [tagged later]', g.name
    assert_nil g.layer
    assert_match(/No group in the model/, T.message(r, 'the model'))
  end

  def test_empty_tag_is_ignored
    g = group('Odd [tag:   ]')
    assert_equal 0, T.apply(@m, [g])[:groups]
    assert_equal 'Odd [tag:   ]', g.name
  end

  def test_error_aborts_operation
    bad = group('X [tag: Y]')
    def bad.layer=(_v); raise 'boom'; end
    assert_raises(RuntimeError) { T.apply(@m, [bad]) }
    assert_equal [:abort], @m.ops.last
  end
end
