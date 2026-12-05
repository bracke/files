separate (Check_All)
   procedure Check_Host_Questions is
      --  Whether Text asks the build's OS string (comments aside).
      function Asks_Build_OS (Text : String) return Boolean is
        (Ada.Strings.Fixed.Index (Code_Of (Text), "Alire_Host_OS") > 0);

      --  What the guard must tell apart, checked before any source.
      Samples : constant Guard_Sample_List :=
        [Sample ("if Files_Config.Alire_Host_OS = ""windows"" then", Flagged => True),
         Sample ("Name : constant String := Files_Config.Alire_Host_OS;", Flagged => True),
         Sample ("--  Alire_Host_OS is what the build ran on" & ASCII.LF & "null;", Flagged => False),
         Sample ("if Hostkit.Host.Current = Hostkit.Host.Windows then", Flagged => False)];
   begin
      Require_Tells_Apart
        ("Check_Host_Questions", "sample", Samples, Asks_Build_OS'Access,
         Flagged_Is => "a question of the build's OS", Quiet_Is => "a question of the host's");
      --  Src_Files reports the scan broken when it finds too few sources.
      for Item of Src_Files ("*.ad?", "Check_Host_Questions", Floor => 100) loop
         declare
            Path : constant String := To_String (Item);
         begin
            if Asks_Build_OS (Src_Text (Path)) then
               Report (Path & ": asks the build's OS string; use Hostkit.Host.Current");
            end if;
         end;
      end loop;
   end Check_Host_Questions;
