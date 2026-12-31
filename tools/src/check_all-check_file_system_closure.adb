separate (Check_All)
   procedure Check_File_System_Closure is
      --  Files.File_System takes the classification it maps items by
      --  (Files.File_Types.Classification), never the settings, and sits
      --  below everything but the jobs layer, the streams and the leaves: an
      --  allow-list of what the units its specs, bodies and subunits reach,
      --  however indirectly, may be (a unit reached brings its parents in
      --  too). Anything else -- Files.Settings, the undo history, the model,
      --  a new unit above it -- is refused with the chain that reaches it.
      function Allowed (Unit : String) return Boolean is
        (not In_Family (Unit, "files")
         or else In_Family (Unit, "files.file_system")
         or else In_Family (Unit, "files.jobs")
         or else In_Family (Unit, "files.io")
         or else In_Family (Unit, "files.images")
         or else Unit = "files.documents"
         or else Unit = "files.documents.held_files"
         or else Unit in "files.items" | "files.item_lists" | "files.file_types" | "files.paste"
         or else Is_Leaf_Unit (Unit));

      LF : constant Character := ASCII.LF;
   begin
      Check_Layer_Closure
        (Guard   => "Check_File_System_Closure",
         Family  => "files.file_system",
         Layer   => "Files.File_System",
         Past    => "past what the file system may use",
         Allowed => Allowed'Access,
         Samples =>
           [Sample ("files.file_system.x:files.settings", Flagged => True),
            --  Through a helper: Items naming the undo history.
            Sample ("files.file_system:files.items" & LF & "files.items:files.undo.history", Flagged => True),
            --  Through a parent: nothing names Files.IO, its child does.
            Sample ("files.file_system:files.io.y" & LF & "files.io:files.folder_size", Flagged => True),
            Sample ("files.file_system:files.jobs.context" & LF & "files.jobs.context:files.io.y"
                    & LF & "files.io.y:files.types", Flagged => False)],
         --  The closure is some forty units today; far fewer means the with
         --  scan read nothing and the guard would pass for nothing.
         Floor   => 25);
   end Check_File_System_Closure;
