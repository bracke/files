separate (Check_All.Check_Test_Only_Api)
   procedure Check_Spec (Path : String) is
      Text  : constant String := Project_Tools.Files.Read_Raw_File (Path);
      Stem  : constant String := Ada.Directories.Base_Name (Path);
      Unit  : constant String := Unit_Of_File (Path);
      --  The library unit's private part starts at a line "private" alone.
      Split : Natural := 0;
      Own   : Unbounded_String := To_Unbounded_String (Stem & ".ads" & ASCII.LF & Stem & ".adb" & ASCII.LF);
   begin
      declare
         Line_Start : Positive := Text'First;
      begin
         for Index in Text'Range loop
            if Text (Index) = ASCII.LF then
               declare
                  Line : constant String :=
                    Ada.Strings.Fixed.Trim (Text (Line_Start .. Index - 1), Ada.Strings.Right);
               begin
                  if Line = "private" or else Line = "private" & ASCII.CR then
                     Split := Line_Start;
                     exit;
                  end if;
               end;
               Line_Start := Index + 1;
            end if;
         end loop;
      end;
      for Item of Project_Tools.Files.List_Tree (Src, Stem & "-*.adb", Generated_Directories) loop
         if Is_Subunit_Of (To_String (Item), Unit) then
            Append (Own, Ada.Directories.Simple_Name (To_String (Item)) & ASCII.LF);
         end if;
      end loop;
      declare
         Public : constant Token_List :=
           Tokens_Of (Text (Text'First .. (if Split = 0 then Text'Last else Split - 1)));
         Header : Natural := 0;
      begin
         --  Past the unit's own header (a generic's formal part included).
         for Index in Public.First_Index .. Public.Last_Index loop
            if Is_Word (Public (Index), "package") then
               Header := Index;
               exit;
            end if;
         end loop;
         if Header = 0 then
            return;
         end if;
         for Index in Header + 1 .. Public.Last_Index loop
            if Declares (Public, Index) and then not Overrides (Public, Index) then
               declare
                  Name      : constant String := To_String (Public (Index + 1).Text);
                  Full      : constant String := Unit & "." & Name;
                  Uses      : Natural := 0;
                  Elsewhere : Boolean := False;
                  Least, Most : Natural;
                  Formal_Names, Formal_Kinds : Unbounded_String;

                  --  Whether another declaration of Name in this spec's
                  --  visible part takes Arity parameters: a use passing
                  --  them calls that one, not this one's result indexed.
                  function Other_Overload_Takes (Arity : Integer) return Boolean is
                     Other_Least, Other_Most : Natural;
                  begin
                     for Spot in Header + 1 .. Public.Last_Index loop
                        if Spot /= Index and then Declares (Public, Spot)
                          and then To_String (Public (Spot + 1).Text) = Name
                        then
                           Profile_Range (Public, Spot + 1, Other_Least, Other_Most);
                           if Arity >= Other_Least and then Arity <= Other_Most then
                              return True;
                           end if;
                        end if;
                     end loop;
                     return False;
                  end Other_Overload_Takes;

                  --  A use in another file that can call this declaration:
                  --  one passing as many parameters as it takes, so an
                  --  overload only the suite calls is not kept public by
                  --  its namesake's calls.
                  --  Whether every formal a use names in a named
                  --  association ("a,b,") is one of this declaration's.
                  function Names_Fit (Named : String) return Boolean is
                     From : Positive := Named'First;
                  begin
                     for Spot in Named'Range loop
                        if Named (Spot) = ',' then
                           if Ada.Strings.Fixed.Index
                                ("," & To_String (Formal_Names), "," & Named (From .. Spot)) = 0
                           then
                              return False;
                           end if;
                           From := Spot + 1;
                        end if;
                     end loop;
                     return True;
                  end Names_Fit;

                  --  The Position'th of the comma-terminated List, "" past
                  --  its end.
                  function Field (List : String; Position : Positive) return String is
                     From  : Positive := List'First;
                     Count : Natural := 0;
                  begin
                     for Spot in List'Range loop
                        if List (Spot) = ',' then
                           Count := Count + 1;
                           if Count = Position then
                              return List (From .. Spot - 1);
                           end if;
                           From := Spot + 1;
                        end if;
                     end loop;
                     return "";
                  end Field;

                  --  Whether the positional arguments' known types ("t,,u,")
                  --  rule this declaration out: one argument is of the type
                  --  another overload of Name takes at its place, and not
                  --  of this one's. Types told apart only by a subtype or a
                  --  derivation are never ruled out: only an exact match of
                  --  a sibling's counts.
                  function Ruled_Out (Kinds : String) return Boolean is
                     Position : Natural := 0;
                     From     : Positive := Kinds'First;
                  begin
                     for Spot in Kinds'Range loop
                        if Kinds (Spot) = ',' then
                           Position := Position + 1;
                           declare
                              Kind : constant String := Kinds (From .. Spot - 1);
                              Mine : constant String := Field (To_String (Formal_Kinds), Position);
                           begin
                              if Kind /= "" and then Mine /= "" and then Kind /= Mine then
                                 for Other_Spot in Header + 1 .. Public.Last_Index loop
                                    if Other_Spot /= Index and then Declares (Public, Other_Spot)
                                      and then To_String (Public (Other_Spot + 1).Text) = Name
                                    then
                                       declare
                                          Other_Names, Other_Kinds : Unbounded_String;
                                       begin
                                          Formals_Of (Public, Other_Spot + 1, Other_Names, Other_Kinds);
                                          if Field (To_String (Other_Kinds), Position) = Kind then
                                             return True;
                                          end if;
                                       end;
                                    end if;
                                 end loop;
                              end if;
                           end;
                           From := Spot + 1;
                        end if;
                     end loop;
                     return False;
                  end Ruled_Out;

                  procedure Other (Line : String; Number : Positive) is
                     pragma Unreferenced (Number);
                     Tab    : constant Natural := Ada.Strings.Fixed.Index (Line, [1 => ASCII.HT]);
                     Second : constant Natural :=
                       Ada.Strings.Fixed.Index (Line (Tab + 1 .. Line'Last), [1 => ASCII.HT]);
                     Third  : constant Natural :=
                       Ada.Strings.Fixed.Index (Line (Second + 1 .. Line'Last), [1 => ASCII.HT]);
                     Arity  : constant Integer := Integer'Value (Line (Tab + 1 .. Second - 1));
                     Named  : constant String := Line (Second + 1 .. Third - 1);
                     Kinds  : constant String := Line (Third + 1 .. Line'Last);
                  begin
                     if not Has_Line (To_String (Own), Line (Line'First .. Tab - 1))
                       and then Fits (Arity, Least, Most,
                                      Indexed => Is_Word (Public (Index), "function")
                                        and then not Other_Overload_Takes (Arity))
                       and then Names_Fit (Named)
                       and then not Ruled_Out (Kinds)
                     then
                        Elsewhere := True;
                     end if;
                  end Other;

                  procedure Inherited (Deriving : String; Number : Positive) is
                     pragma Unreferenced (Number);
                  begin
                     if Named_In.Contains (Deriving & "." & Name) then
                        For_Each_Line (Named_In.Element (Deriving & "." & Name), Other'Access);
                     end if;
                  end Inherited;
               begin
                  Profile_Range (Public, Index + 1, Least, Most);
                  Formals_Of (Public, Index + 1, Formal_Names, Formal_Kinds);
                  if Named_In.Contains (Full) then
                     For_Each_Line (Named_In.Element (Full), Other'Access);
                  end if;
                  if Derived_In.Contains (Unit) then
                     For_Each_Line (Derived_In.Element (Unit), Inherited'Access);
                  end if;
                  --  The public part's own uses: a generic's actual, a
                  --  default. One in the private part is the unit's own,
                  --  as one in its body is.
                  for Spot in Public.First_Index .. Public.Last_Index loop
                     if Is_Word (Public (Spot), Name) and then not Is_No_Use (Public, Spot) then
                        Uses := Uses + 1;
                     end if;
                  end loop;
                  if not Elsewhere and then Uses = 0 and then not Has_Line (Exempt, Full) then
                     Report (Path & ": " & Name & " is public, but only its own unit and the suite name it;"
                        & " declare it in the private part and reach it through a *.Testing child");
                  end if;
               end;
            end if;
         end loop;
      end;
   end Check_Spec;
