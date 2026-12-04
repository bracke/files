separate (Check_All)
   procedure Check_No_User_Text_Literals (Path : String) is
      procedure Found (Line : Positive; Literal : String) is
      begin
         Report (Path & ":" & Natural'Image (Line) & ": hard-coded user-visible text literal: " & Literal);
      end Found;
   begin
      Scan_User_Text (To_String (Project_Tools.Text.Read_Text_File (Path)), Found'Access);
   end Check_No_User_Text_Literals;
