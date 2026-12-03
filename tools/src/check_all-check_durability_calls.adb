separate (Check_All)
   procedure Check_Durability_Calls is
      Units       : constant String := "hostkit.durability";
      All_Aliases : constant String := Package_Aliases (Units, Ada_Sources);

      --  Whether Name is one of Hostkit.Durability's flushes.
      function Flushes (Name : String) return Boolean is
        (Name'Length > 24 and then Name (Name'First .. Name'First + 23) = "hostkit.durability.sync_");

      --  Whether Toks calls a flush of Hostkit's, read through Aliases, the
      --  source's own renamings and the use clauses it sees.
      function Calls_Flush (Toks : Tokens.Token_List; Aliases : String) return Boolean is
         Found : Boolean := False;

         procedure Note (Name : String; Next : Positive) is
            pragma Unreferenced (Next);
         begin
            Found := Found or else Flushes (Name);
         end Note;
      begin
         For_Each_Resolved_Call (Toks, Aliases, Units, Note'Access);
         return Found;
      end Calls_Flush;

      function Sample_Flushes (Text : String) return Boolean is
        (Calls_Flush (Tokens.Tokens_Of (Text), ""));

      --  What the guard must tell apart, checked before any source.
      Samples : constant Guard_Sample_List :=
        [Sample ("Hostkit.Durability.Sync_File (P);", Flagged => True),
         Sample ("package HD renames Hostkit.Durability;" & ASCII.LF & "HD.Sync_Directory (P);", Flagged => True),
         Sample ("use Hostkit.Durability;" & ASCII.LF & "Sync_File (P);", Flagged => True),
         Sample ("procedure Flush (P : String) renames Hostkit.Durability.Sync_File;" & ASCII.LF & "Flush (P);",
                 Flagged => True),
         Sample ("Files.IO.Durability.Sync_File (P);", Flagged => False),
         Sample ("Sync_File (P);", Flagged => False)];
   begin
      Require_Tells_Apart
        ("Check_Durability_Calls", "sample", Samples, Sample_Flushes'Access,
         Flagged_Is => "a flush of Hostkit's", Quiet_Is => "an allowed call");
      for Item of Project_Tools.Files.List_Tree (Root & "/src", "*.ad?", Generated_Directories) loop
         declare
            Path : constant String := To_String (Item);
            Toks : constant Tokens.Token_List :=
              Tokens.Token_Vectors."&"
                (Uses_Seen_By (Path), Tokens.Tokens_Of (Project_Tools.Files.Read_Raw_File (Path)));
         begin
            if Ada.Directories.Simple_Name (Path) /= "files-io-durability.adb"
              and then Calls_Flush (Toks, Aliases_Seen_By (All_Aliases, Unit_Of_File (Path)))
            then
               Report
                 (Path & ": flushes with Hostkit.Durability.Sync_*; use Files.IO.Durability, which tests can fail");
            end if;
         end;
      end loop;
   end Check_Durability_Calls;
