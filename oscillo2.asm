; ============================================================
; OSCILLOSCOPE DIDACTIQUE 8086 - EMU8086 / DOS .COM
; ------------------------------------------------------------
; Souris : cliquer sur les boutons du menu (pilote INT 33h requis).
; Clavier : 1..4 formes | + / - amplitude | P ou Espace pause
;          Q ou Echap quitter.
; Ecran texte VGA 80x25, trace coloree et animee.
; Chaque colonne relie les echantillons voisins pour obtenir des
; formes lisibles : carre, triangle, dent de scie et sinus.
; ============================================================

ORG 100h
JMP start

wave_type       DB 1             ; 1 carre, 2 triangle, 3 scie, 4 sinus
amplitude       DB 4             ; divisions verticales : 1..5
paused          DB 0
mouse_ok        DB 0
mouse_down      DB 0
redraw          DB 1
frame_phase     DW 0
last_tick       DW 0
sample_y        DB 0
previous_y      DB 0
row_cursor      DB 0
row_end         DB 0
trace_color     DB 0Eh

header          DB '  OSCILLOSCOPE 8086  |  LABORATOIRE DE SIGNAUX$'
btn_square      DB '[1] CARRE$'
btn_triangle    DB '[2] TRIANGLE$'
btn_saw         DB '[3] SCIE$'
btn_sine        DB '[4] SINUS$'
btn_pause       DB '[P] PAUSE$'
btn_quit        DB '[Q] QUITTER$'
label_signal    DB 'SIGNAL :$'
name_square     DB 'ONDE CARREE - deux niveaux avec transitions verticales$'
name_triangle   DB 'ONDE TRIANGULAIRE - pente montante puis descendante$'
name_saw        DB 'DENT DE SCIE - rampe lineaire puis retour brusque$'
name_sine       DB 'SINUSOIDE - variation periodique et arrondie$'
label_amp       DB 'AMPLITUDE (divisions) :$'
minus_button    DB '[-]$'
plus_button     DB '[+]$'
label_status    DB 'ETAT :$'
status_run      DB 'ANIMATION ACTIVE$'
status_pause    DB 'PAUSE - P/ESPACE POUR REPRENDRE$'
help_line       DB 'Cliquer un bouton ou utiliser les touches indiquees. Une division = une cellule verticale.$'

; Sinus quantifie : 32 echantillons sur une periode, centre a 5.
sine_table      DB 5,6,7,8,9,10,10,10,9,8,7,6,5,4,3,2
                DB 1,0,0,0,1,2,3,4,5,6,7,8,9,10,10,10

start:
    MOV AX, 0003h
    INT 10h
    MOV AX, 0B800h
    MOV ES, AX

    ; La souris est optionnelle : le clavier reste toujours actif.
    XOR AX, AX
    INT 33h
    CMP AX, 0FFFFh
    JNE mouse_unavailable
    MOV mouse_ok, 1
    MOV AX, 0001h
    INT 33h
mouse_unavailable:
    MOV AH, 00h
    INT 1Ah
    MOV last_tick, DX
    CALL draw_screen

main_loop:
    CALL read_keyboard
    CALL read_mouse

    ; Un tick BIOS vaut environ 55 ms : rafraichissement < 0,1 s.
    MOV AH, 00h
    INT 1Ah
    MOV AX, DX
    SUB AX, last_tick
    CMP AX, 1
    JB check_redraw
    MOV AH, 00h
    INT 1Ah
    MOV last_tick, DX
    CMP paused, 0
    JNE check_redraw
    INC frame_phase
    MOV redraw, 1

check_redraw:
    CMP redraw, 0
    JE main_loop
    MOV redraw, 0
    CALL draw_screen
    JMP main_loop

; Lecture clavier non bloquante.
read_keyboard PROC
    PUSH AX
    MOV AH, 01h
    INT 16h
    JZ keyboard_done
    MOV AH, 00h
    INT 16h
    CMP AL, 27
    JE quit_program
    CMP AL, 'q'
    JE quit_program
    CMP AL, 'Q'
    JE quit_program
    CMP AL, 'p'
    JE toggle_pause
    CMP AL, 'P'
    JE toggle_pause
    CMP AL, ' '
    JE toggle_pause
    CMP AL, '1'
    JE select_square
    CMP AL, '2'
    JE select_triangle
    CMP AL, '3'
    JE select_saw
    CMP AL, '4'
    JE select_sine
    CMP AL, '+'
    JE increase_amplitude
    CMP AL, '='
    JE increase_amplitude
    CMP AL, '-'
    JE decrease_amplitude
    JMP keyboard_done
select_square:
    MOV wave_type, 1
    JMP changed
select_triangle:
    MOV wave_type, 2
    JMP changed
select_saw:
    MOV wave_type, 3
    JMP changed
select_sine:
    MOV wave_type, 4
    JMP changed
toggle_pause:
    XOR paused, 1
    JMP changed
increase_amplitude:
    CMP amplitude, 5
    JAE keyboard_done
    INC amplitude
    JMP changed
decrease_amplitude:
    CMP amplitude, 1
    JBE keyboard_done
    DEC amplitude
changed:
    MOV redraw, 1
keyboard_done:
    POP AX
    RET
read_keyboard ENDP

quit_program:
    MOV AX, 0003h
    INT 10h
    MOV AX, 4C00h
    INT 21h

; Clics sur les zones des boutons. Coordonnees souris VGA usuelles:
; 8 pixels par colonne texte, 8 pixels par ligne texte.
read_mouse PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    CMP mouse_ok, 0
    JE mouse_done
    MOV AX, 0003h
    INT 33h
    TEST BX, 1
    JZ mouse_released
    CMP mouse_down, 1
    JE mouse_done
    MOV mouse_down, 1

    ; Ligne des boutons : ligne texte 1 (y pixels 8..15).
    CMP DX, 8
    JB mouse_done
    CMP DX, 16
    JAE mouse_done
    CMP CX, 112
    JB click_square
    CMP CX, 240
    JB click_triangle
    CMP CX, 336
    JB click_saw
    CMP CX, 440
    JB click_sine
    CMP CX, 456
    JB mouse_done
    CMP CX, 552
    JB click_pause
    JMP click_quit
click_square:
    MOV wave_type, 1
    JMP mouse_changed
click_triangle:
    MOV wave_type, 2
    JMP mouse_changed
click_saw:
    MOV wave_type, 3
    JMP mouse_changed
click_sine:
    MOV wave_type, 4
    JMP mouse_changed
click_pause:
    XOR paused, 1
    JMP mouse_changed
click_quit:
    JMP quit_program

    ; +/- amplitudes sur la ligne texte 4 (y pixels 32..39).
mouse_released:
    MOV mouse_down, 0
    JMP mouse_done
mouse_changed:
    MOV redraw, 1
mouse_done:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
read_mouse ENDP

; Affiche une chaine terminee par '$'.
; Entree : DS:SI chaine, ES:DI cellule video, BL attribut.
write_text PROC
    PUSH AX
write_loop:
    LODSB
    CMP AL, '$'
    JE write_done
    MOV ES:[DI], AL
    MOV ES:[DI+1], BL
    ADD DI, 2
    JMP write_loop
write_done:
    POP AX
    RET
write_text ENDP

; Ecrit un caractere/attribut dans la cellule DI.
; Entree : AL caractere, AH attribut, DI offset video.
put_cell PROC
    MOV ES:[DI], AX
    RET
put_cell ENDP

draw_screen PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    ; Effacement complet de l'ecran texte.
    XOR DI, DI
    MOV CX, 2000
    MOV AX, 0720h
clear_screen:
    MOV ES:[DI], AX
    ADD DI, 2
    LOOP clear_screen

    ; Titre et boutons (couleur differente pour le signal actif).
    MOV SI, OFFSET header
    MOV DI, 0
    MOV BL, 1Fh
    CALL write_text

    MOV SI, OFFSET btn_square
    MOV DI, (1*80+1)*2
    MOV BL, 70h
    CMP wave_type, 1
    JNE draw_square_button
    MOV BL, 0E0h
 draw_square_button:
    CALL write_text
    MOV SI, OFFSET btn_triangle
    MOV DI, (1*80+15)*2
    MOV BL, 70h
    CMP wave_type, 2
    JNE draw_triangle_button
    MOV BL, 0B0h
 draw_triangle_button:
    CALL write_text
    MOV SI, OFFSET btn_saw
    MOV DI, (1*80+31)*2
    MOV BL, 70h
    CMP wave_type, 3
    JNE draw_saw_button
    MOV BL, 0D0h
 draw_saw_button:
    CALL write_text
    MOV SI, OFFSET btn_sine
    MOV DI, (1*80+43)*2
    MOV BL, 70h
    CMP wave_type, 4
    JNE draw_sine_button
    MOV BL, 0A0h
 draw_sine_button:
    CALL write_text
    MOV SI, OFFSET btn_pause
    MOV DI, (1*80+57)*2
    MOV BL, 30h
    CALL write_text
    MOV SI, OFFSET btn_quit
    MOV DI, (1*80+68)*2
    MOV BL, 40h
    CALL write_text

    ; Choisir la couleur et le nom du signal.
    CMP wave_type, 1
    JE show_square_name
    CMP wave_type, 2
    JE show_triangle_name
    CMP wave_type, 3
    JE show_saw_name
    MOV trace_color, 0Ah
    MOV SI, OFFSET name_sine
    JMP show_name
show_square_name:
    MOV trace_color, 0Eh
    MOV SI, OFFSET name_square
    JMP show_name
show_triangle_name:
    MOV trace_color, 0Bh
    MOV SI, OFFSET name_triangle
    JMP show_name
show_saw_name:
    MOV trace_color, 0Dh
    MOV SI, OFFSET name_saw
show_name:
    MOV DI, (3*80+3)*2
    MOV BL, 0Fh
    CALL write_text

    ; Amplitude, bouton decrement/increment et etat de l'animation.
    MOV SI, OFFSET label_amp
    MOV DI, (4*80+3)*2
    MOV BL, 0Fh
    CALL write_text
    MOV SI, OFFSET minus_button
    MOV DI, (4*80+28)*2
    MOV BL, 0Ch
    CALL write_text
    MOV AL, amplitude
    ADD AL, '0'
    MOV AH, 0Eh
    MOV DI, (4*80+34)*2
    MOV ES:[DI], AX
    MOV SI, OFFSET plus_button
    MOV DI, (4*80+37)*2
    MOV BL, 0Ah
    CALL write_text

    MOV SI, OFFSET label_status
    MOV DI, (4*80+45)*2
    MOV BL, 0Fh
    CALL write_text
    CMP paused, 0
    JNE draw_paused
    MOV SI, OFFSET status_run
    MOV BL, 0Ah
    JMP draw_status
draw_paused:
    MOV SI, OFFSET status_pause
    MOV BL, 0Ch
draw_status:
    MOV DI, (4*80+52)*2
    CALL write_text

    ; Cadre du graphe, colonnes 3..76, lignes 7..19.
    MOV CX, 74
    MOV DI, (6*80+3)*2
    MOV AX, 082Dh
top_border:
    MOV ES:[DI], AX
    ADD DI, 2
    LOOP top_border
    MOV CX, 74
    MOV DI, (19*80+3)*2
bottom_border:
    MOV ES:[DI], AX
    ADD DI, 2
    LOOP bottom_border
    MOV CX, 11
    MOV BX, 7
side_border:
    MOV AX, BX
    MOV DX, 80
    MUL DX
    ADD AX, 3
    SHL AX, 1
    MOV DI, AX
    MOV AX, 0823h
    MOV ES:[DI], AX
    ADD DI, 146
    MOV ES:[DI], AX
    INC BX
    LOOP side_border

    ; Axe central et repere vertical discret.
    MOV CX, 72
    MOV DI, (13*80+4)*2
    MOV AX, 082Dh
center_axis:
    MOV ES:[DI], AX
    ADD DI, 2
    LOOP center_axis

    ; Signal : 72 colonnes. Les segments verticaux relient les points.
    MOV previous_y, 13
    MOV BX, 0
trace_loop:
    MOV AX, BX
    ADD AX, frame_phase
    AND AX, 31
    CALL calculate_wave           ; DX = hauteur signee
    MOV AX, 13
    SUB AX, DX
    CMP AX, 8
    JGE trace_min_ok
    MOV AX, 8
trace_min_ok:
    CMP AX, 18
    JLE trace_max_ok
    MOV AX, 18
trace_max_ok:
    MOV sample_y, AL

    MOV AL, sample_y
    CMP AL, previous_y
    JAE segment_increasing
    MOV row_cursor, AL
    MOV AL, previous_y
    MOV row_end, AL
    JMP draw_segment
segment_increasing:
    MOV AL, previous_y
    MOV row_cursor, AL
    MOV AL, sample_y
    MOV row_end, AL

draw_segment:
    MOV AL, row_cursor
    XOR AH, AH
    MOV CX, 80
    MUL CX
    ADD AX, BX
    ADD AX, 4
    SHL AX, 1
    MOV DI, AX
    MOV AL, 219
    MOV AH, trace_color
    MOV ES:[DI], AX
    MOV AL, row_cursor
    CMP AL, row_end
    JAE segment_done
    INC row_cursor
    JMP draw_segment
segment_done:
    MOV AL, sample_y
    MOV previous_y, AL
    INC BX
    CMP BX, 72
    JB trace_loop

    ; Bas de page : mode d'emploi et signification des formes.
    MOV SI, OFFSET help_line
    MOV DI, (22*80+0)*2
    MOV BL, 07h
    CALL write_text

    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
draw_screen ENDP

; Calcule la hauteur du signal pour la phase AX (0..31).
; Sortie DX signee, de -amplitude a +amplitude.
calculate_wave PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH SI
    MOV SI, AX
    CMP wave_type, 1
    JE calc_square
    CMP wave_type, 2
    JE calc_triangle
    CMP wave_type, 3
    JE calc_saw
    JMP calc_sine

calc_square:
    XOR DX, DX
    MOV DL, amplitude
    CMP SI, 16
    JB calc_done
    NEG DX
    JMP calc_done

; Triangle symetrique : une montee lineaire et une descente lineaire.
calc_triangle:
    MOV AX, SI
    CMP AX, 16
    JB triangle_phase_ready
    MOV AX, 31
    SUB AX, SI
triangle_phase_ready:
    XOR BX, BX
    MOV BL, amplitude
    SHL BX, 1
    MUL BX
    MOV BX, 15
    XOR DX, DX
    DIV BX
    XOR BX, BX
    MOV BL, amplitude
    SUB AX, BX
    CWD
    MOV DX, AX
    JMP calc_done

; Scie descendante : rampe constante de +A vers -A, saut de retour.
calc_saw:
    MOV AX, SI
    XOR BX, BX
    MOV BL, amplitude
    SHL BX, 1
    MUL BX
    MOV BX, 31
    XOR DX, DX
    DIV BX
    XOR BX, BX
    MOV BL, amplitude
    SUB BX, AX
    MOV AX, BX
    CWD
    MOV DX, AX
    JMP calc_done

calc_sine:
    MOV BX, SI
    MOV AL, sine_table[BX]
    XOR AH, AH
    SUB AX, 5
    XOR BX, BX
    MOV BL, amplitude
    IMUL BX
    MOV BX, 5
    CWD
    IDIV BX
    MOV DX, AX

calc_done:
    POP SI
    POP CX
    POP BX
    POP AX
    RET
calculate_wave ENDP

END start
