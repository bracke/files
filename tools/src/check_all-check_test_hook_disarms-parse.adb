separate (Check_All.Check_Test_Hook_Disarms)
   procedure Parse (Toks : Token_List; Frames : out Frame_Vectors.Vector; Balanced : out Boolean) is
      Stack : Frame_Vectors.Vector;
      Index : Positive := Toks.First_Index;
      --  The "begin"s still to come of declare expressions, which no
      --  "end" closes.
      Expression_Begins : Natural := 0;

      procedure Push (Kind : Frame_Kind; Started : Boolean; Name : String := "") is
      begin
         Stack.Append
           (Frame'
              (Kind    => Kind,
               Name    => To_Unbounded_String (Name),
               Start   => Index,
               Body_At => (if Started then Index else 0),
               Handler => 0,
               Stop    => 0));
      end Push;

      function Awaits_Begin return Boolean is
        (not Stack.Is_Empty and then Stack.Last_Element.Kind /= Other and then Stack.Last_Element.Body_At = 0);
   begin
      Frames.Clear;
      Balanced := True;
      while Index <= Toks.Last_Index loop
         if Toks (Index).Kind = Word then
            declare
               Text       : constant String := To_String (Toks (Index).Text);
               After_End  : constant Boolean := Word_At (Toks, Index - 1, "end");
               After_Open : constant Boolean := Symbol_At (Toks, Index - 1, "(");
            begin
               if Text = "procedure" or else Text = "function" or else Text = "entry" then
                  if not After_End and then Opens_Subprogram_Body (Toks, Index) then
                     Push
                       (Subprogram,
                        Started => False,
                        Name    => (if Index < Toks.Last_Index then To_String (Toks (Index + 1).Text) else ""));
                  end if;
               elsif Text = "package"
                 or else ((Text = "task" or else Text = "protected")
                          and then not Word_At (Toks, Index - 1, "access"))
               then
                  if not After_End and then Opens_Program_Unit (Toks, Index) then
                     Push (Program_Unit, Started => False);
                  end if;
               elsif Text = "declare" then
                  if After_Open then
                     Expression_Begins := Expression_Begins + 1;
                  else
                     Push (Block, Started => False);
                  end if;
               elsif Text = "begin" then
                  if Expression_Begins > 0 then
                     Expression_Begins := Expression_Begins - 1;
                  elsif Awaits_Begin then
                     Stack (Stack.Last_Index).Body_At := Index;
                  else
                     Push (Block, Started => True);
                  end if;
               elsif Text = "if" or else Text = "case" then
                  --  Not a conditional or case expression, which no "end" closes.
                  if not After_End and then not After_Open then
                     Push (Other, Started => True);
                  end if;
               elsif Text = "loop" or else Text = "select" or else Text = "do" then
                  if not After_End then
                     Push (Other, Started => True);
                  end if;
               elsif Text = "record" then
                  if not After_End and then not Word_At (Toks, Index - 1, "null") then
                     Push (Other, Started => True);
                  end if;
               elsif Text = "exception" then
                  --  Not the declaration of one ("Failed : exception;").
                  if not Symbol_At (Toks, Index - 1, ":")
                    and then not Stack.Is_Empty
                    and then Stack.Last_Element.Kind /= Other
                    and then Stack.Last_Element.Body_At > 0
                  then
                     Stack (Stack.Last_Index).Handler := Index;
                  end if;
               elsif Text = "end" then
                  if Stack.Is_Empty then
                     Balanced := False;
                     return;
                  end if;
                  declare
                     Closed : Frame := Stack.Last_Element;
                  begin
                     Closed.Stop := Index;
                     Frames.Append (Closed);
                     Stack.Delete_Last;
                  end;
                  if Word_At (Toks, Index + 1, "if")
                    or else Word_At (Toks, Index + 1, "loop")
                    or else Word_At (Toks, Index + 1, "case")
                    or else Word_At (Toks, Index + 1, "select")
                    or else Word_At (Toks, Index + 1, "record")
                    or else Word_At (Toks, Index + 1, "return")
                  then
                     Index := Index + 1;
                  end if;
               end if;
            end;
         end if;
         Index := Index + 1;
      end loop;
      Balanced := Stack.Is_Empty;
   end Parse;
