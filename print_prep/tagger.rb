# Print Prep — "Tags from names".
#
# File formats such as COLLADA (.dae) can't carry SketchUp tags, but they keep
# group names. A model prepared elsewhere can therefore put the tag in the
# name, e.g.
#
#   Ground floor - left [tag: A - left]
#
# SketchUp's COLLADA import cuts names at the first space, so files written by
# other tools use a space-free form instead, where "_" stands for a space:
#
#   Ground_floor_-_left__tag__A_-_left   ->   "Ground floor - left", tag "A - left"
#
# This command walks the selection (or the whole model), puts every group or
# component whose name ends in "[tag: ...]" on that tag (creating it if
# needed), and removes the bracket from the name. Nested groups each get their
# own tag; SketchUp hides an object when its own tag or any parent's tag is
# off, so a "floor" tag on an outer group and a "side" tag on inner groups can
# be toggled independently.
#
# This is the only Print Prep command that changes the model. It runs as one
# operation, so a single Undo reverts it.

module BrunoTools
  module PrintPrep
    module Tagger
      TAG_RE  = /\s*\[\s*tag\s*[:=]\s*([^\]]+?)\s*\]\s*\z/i
      SAFE_RE = /__tag__(.+)\z/i

      # Returns [clean_name, tag] or nil when the name carries no tag.
      def self.parse(name)
        name = name.to_s
        if (m = name.match(TAG_RE))
          tag = clean_tag(m[1])
          return tag && [name.sub(TAG_RE, ''), tag]
        end
        if (m = name.match(SAFE_RE))
          tag = clean_tag(m[1].tr('_', ' '))
          return tag && [name.sub(SAFE_RE, '').tr('_', ' ').strip, tag]
        end
        nil
      end

      # Returns a summary hash: { groups:, tags: [names], created: [names] }.
      def self.apply(model, entities)
        result = { groups: 0, tags: [], created: [] }
        state  = { def_tags: {}, walked: {} }
        model.start_operation('Tags from names', true)
        begin
          entities.each { |e| visit(model, e, state, result) }
          model.commit_operation
        rescue StandardError
          model.abort_operation
          raise
        end
        result[:tags].uniq!
        result
      end

      def self.visit(model, e, state, result)
        return unless e.is_a?(Sketchup::Group) || e.is_a?(Sketchup::ComponentInstance)
        defn = e.definition
        # The definition is read (and its name cleaned) once, then its tag is
        # reused for every instance of it.
        state[:def_tags][defn] = take_definition_tag(defn) unless state[:def_tags].key?(defn)
        tag = take_instance_tag(e) || state[:def_tags][defn] || nil
        if tag
          layer = model.layers[tag]
          unless layer
            layer = model.layers.add(tag)
            result[:created] << tag
          end
          e.layer = layer
          result[:groups] += 1
          result[:tags] << tag
        end
        # A component definition is shared by its instances: walk it once.
        return if state[:walked][defn]
        state[:walked][defn] = true
        defn.entities.each { |c| visit(model, c, state, result) }
      end

      # "[tag: X]" can sit on the instance name or on the definition name
      # (importers differ in which one they fill). Both helpers strip the
      # bracket and return X, or nil when the name carries no tag.
      def self.take_instance_tag(inst)
        name, tag = parse(inst.name)
        return nil unless tag
        inst.name = name
        tag
      end

      def self.take_definition_tag(defn)
        name, tag = parse(defn.name)
        return false unless tag
        defn.name = defn.model.definitions.unique_name(name) unless name.empty?
        tag
      end

      def self.clean_tag(text)
        t = text.to_s.strip
        t.empty? ? nil : t
      end

      def self.message(result, scope_label)
        if result[:groups].zero?
          "No group in #{scope_label} has a name ending in [tag: ...] or __tag__....\n\n" \
            "Name a group like \"Roof - left [tag: B - right]\" and run this again."
        else
          created = result[:created].empty? ? '' : " (new: #{result[:created].join(', ')})"
          "Tagged #{result[:groups]} group(s) with #{result[:tags].size} tag(s)#{created}:\n" \
            "#{result[:tags].join(', ')}\n\nEdit > Undo reverts it."
        end
      end

      # Entry point for the menu item and the dialog button.
      def self.run(selection_only)
        model = Sketchup.active_model
        sel   = model.selection.to_a
        use_selection = selection_only && !sel.empty?
        ents  = use_selection ? sel : model.entities.to_a
        label = use_selection ? 'the selection' : 'the model'
        result = apply(model, ents)
        [result, message(result, label)]
      end
    end
  end
end
