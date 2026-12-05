separate (Check_All)
   procedure Check_Job_Layer is
      --  Files.Jobs sits below the file system: it reaches File_System only
      --  through the Files.Jobs.Storage port, and nothing above it at all.
      --  An allow-list: of the Files units, a Jobs source may reach only its
      --  own family, Files.IO and the leaf units every layer may use, so a
      --  new unit above Jobs is refused without being listed here. What the
      --  family names may not reach past it either: Files.IO or a leaf unit
      --  naming File_System would carry the jobs layer up with it.
      function Allowed (Unit : String) return Boolean is
        (not In_Family (Unit, "files")
         or else In_Family (Unit, "files.jobs")
         or else In_Family (Unit, "files.io")
         or else Is_Leaf_Unit (Unit));

      LF : constant Character := ASCII.LF;
   begin
      Check_Layer_Closure
        (Guard   => "Check_Job_Layer",
         Family  => "files.jobs",
         Layer   => "the jobs layer",
         Past    => "neither Files.Jobs, Files.IO nor a leaf unit",
         Allowed => Allowed'Access,
         Samples =>
           [Sample ("files.jobs.x:files.model", Flagged => True),
            Sample ("files.jobs.x:files.io.y" & LF & "files.io.y:files.model", Flagged => True),
            --  A parent's with: nothing names Files.IO itself, its child does.
            Sample ("files.jobs.x:files.io.y" & LF & "files.io:files.undo.history", Flagged => True),
            Sample ("files.jobs.x:files.io.y" & LF & "files.io:files.types", Flagged => False),
            Sample ("files.jobs.x:files.text_case", Flagged => False)],
         Floor   => 10);
   end Check_Job_Layer;
