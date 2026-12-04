separate (Check_All)
   procedure Check_User_Text_Samples is
      Q : constant Character := '"';

      --  Whether Text holds a literal the scan reports.
      function Flags (Text : String) return Boolean is
         Any : Boolean := False;

         procedure Found (Line : Positive; Literal : String) is
            pragma Unreferenced (Line, Literal);
         begin
            Any := True;
         end Found;
      begin
         Scan_User_Text (Text, Found'Access);
         return Any;
      end Flags;

      function Quoted (Text : String) return String is (Q & Text & Q);
   begin
      Require_Tells_Apart
        (Guard      => "Check_No_User_Text_Literals",
         What       => "sample",
         Samples    =>
           [Sample ("Put_Line (" & Quoted ("Delete this file") & ");", True),
            Sample ("Put_Line (" & Quoted ("Delete") & " & " & Quoted (" file") & ");", True),
            Sample ("X := " & Quoted ("Could not") & " & " & Quoted (" open") & " & Name;", True),
            Sample ("Key := " & Quoted ("command.file.delete") & ";", False),
            Sample ("--  " & Quoted ("Delete this file") & " in a comment", False),
            Sample ("Append_Line (" & Quoted ("label") & " & " & Quoted (" = ") & " & Value);", False),
            Sample ("Append_Line (" & Quoted ("sort_field = ") & " & Value);", False),
            Sample ("pragma Compile_Time_Error (False, " & Quoted ("never in a build") & ");", False),
            Sample ("C := 'a'; D := " & Quoted ("/usr/share/fonts/A B.ttf") & ";", False),
            Sample ("Put_Line (" & Quoted ("runtime-smoke: PASS") & ");", False),
            Sample ("Put_Line (" & Quoted ("runtime-smoke: it all went well") & ");", True),
            Sample ("Put_Line (" & Quoted ("sort field = ") & " & Value);", True)],
         Detect     => Flags'Access,
         Flagged_Is => "a hard-coded phrase",
         Quiet_Is   => "no phrase");
   end Check_User_Text_Samples;
