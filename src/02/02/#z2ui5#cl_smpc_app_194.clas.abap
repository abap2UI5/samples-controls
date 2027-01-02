" @keywords grid sap.ui.layout gridinfo avatar griddata vbox text
" @summary You can use the Grid control to make responsive table-free layouts; here we are using a default indent and span, and specifying the Small settings such that the image and text will stack on a small display.
" @origin sap.ui.layout.sample.GridInfo - https://sdk.openui5.org/entity/sap.ui.layout.Grid/sample/sap.ui.layout.sample.GridInfo (evidence: live 2026-11-15 - part of a collective run; code changed since)
CLASS /z2ui5/cl_smpc_app_194 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_person,
        firstname   TYPE string,
        lastname    TYPE string,
        initials    TYPE string,
        description TYPE string,
      END OF ty_s_person.
    DATA t_persons TYPE STANDARD TABLE OF ty_s_person WITH DEFAULT KEY.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.
    METHODS model_init.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_194 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    me->client = client.
    IF client->check_on_init( ) IS NOT INITIAL.
      model_init( ).
      view_display( ).
    ELSEIF client->check_on_navigated( ) IS NOT INITIAL.
      view_display( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns`     v = `sap.m`
        )->a( n = `xmlns:l`   v = `sap.ui.layout`
        )->a( n = `xmlns:mvc` v = `sap.ui.core.mvc`

        )->ele( n = `Grid` ns = `l`
            )->a( n = `binding`     v = client->_bind( t_persons )
            )->a( n = `class`       v = `sapUiSmallMarginTop`
            )->a( n = `hSpacing`    v = `2`
            )->a( n = `defaultSpan` v = `L6 M6 S10`

            )->ele( n = `content` ns = `l`
                )->ele( `Avatar`
                    )->a( n = `initials`        v = `{0/INITIALS}`
                    )->a( n = `displaySize`     v = `L`
                    )->a( n = `displayShape`    v = `Square`
                    )->a( n = `backgroundColor` v = `Accent6`

                    )->ele( `layoutData`
                        )->tag( n = `GridData` ns = `l`
                            )->a( n = `span`       v = `L3 M3 S8`
                            )->a( n = `linebreakL` v = `true`
                            )->a( n = `linebreakM` v = `true`
                            )->a( n = `linebreakS` v = `true`

                    )->end(
                )->end(

                )->ele( `VBox`
                    )->tag( `Text`
                        )->a( n = `text`  v = `{0/FIRSTNAME} {0/LASTNAME}`
                        )->a( n = `class` v = `nameTitle`
                    )->tag( `Text`
                        )->a( n = `text` v = `{0/DESCRIPTION}`

                )->end(

                )->ele( `Avatar`
                    )->a( n = `initials`        v = `{1/INITIALS}`
                    )->a( n = `displaySize`     v = `L`
                    )->a( n = `displayShape`    v = `Square`
                    )->a( n = `backgroundColor` v = `Accent8`

                    )->ele( `layoutData`
                        )->tag( n = `GridData` ns = `l`
                            )->a( n = `span`       v = `L3 M3 S8`
                            )->a( n = `linebreakL` v = `true`
                            )->a( n = `linebreakM` v = `true`
                            )->a( n = `linebreakS` v = `true`

                    )->end(
                )->end(

                )->ele( `VBox`
                    )->tag( `Text`
                        )->a( n = `text`  v = `{1/FIRSTNAME} {1/LASTNAME}`
                        )->a( n = `class` v = `nameTitle`
                    )->tag( `Text`
                        )->a( n = `text` v = `{1/DESCRIPTION}`

                )->end(

                )->ele( `Avatar`
                    )->a( n = `initials`        v = `{2/INITIALS}`
                    )->a( n = `displaySize`     v = `L`
                    )->a( n = `displayShape`    v = `Square`
                    )->a( n = `backgroundColor` v = `Accent10`

                    )->ele( `layoutData`
                        )->tag( n = `GridData` ns = `l`
                            )->a( n = `span`       v = `L3 M3 S8`
                            )->a( n = `linebreakL` v = `true`
                            )->a( n = `linebreakM` v = `true`
                            )->a( n = `linebreakS` v = `true`

                    )->end(
                )->end(

                )->ele( `VBox`
                    )->tag( `Text`
                        )->a( n = `text`  v = `{2/FIRSTNAME} {2/LASTNAME}`
                        )->a( n = `class` v = `nameTitle`
                    )->tag( `Text`
                        )->a( n = `text` v = `{2/DESCRIPTION}` ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.


  METHOD model_init.

    " Data of the mock model sap/ui/layout/sample/GridInfo/persons.json used by the original sample
    DATA temp1 LIKE t_persons.
    DATA temp2 LIKE LINE OF temp1.
    CLEAR temp1.
    temp2-firstname = `George`.
    temp2-lastname = `Washington`.
    temp2-initials = `GW`.
    temp2-description = `George Washington was the first President of the United States, the commander-in-chief of the Continental Army during the American Revolutionary War, and one of the Founding Fathers of the United States.`.
    INSERT temp2 INTO TABLE temp1.
    temp2-firstname = `Alexandrina`.
    temp2-lastname = `Victoria`.
    temp2-initials = `AV`.
    temp2-description = `Queen Victoria was the monarch of the United Kingdom of Great Britain and Ireland from 20 June 1837 until her death. From 1 May 1876, she used the additional title of Empress of India.`.
    INSERT temp2 INTO TABLE temp1.
    temp2-firstname = `Sigmund`.
    temp2-lastname = `Freud`.
    temp2-initials = `SF`.
    temp2-description = `Sigmund Freud was an Austrian neurologist who became known as the founding father of psychoanalysis.`.
    INSERT temp2 INTO TABLE temp1.
    t_persons = temp1.

  ENDMETHOD.

ENDCLASS.
