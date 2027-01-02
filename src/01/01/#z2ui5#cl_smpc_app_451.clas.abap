" @keywords tabcontainer tab container sap.m tabcontainericons tabcontaineritem form title responsivegridlayout formcontainer formelement text
" @summary This example shows how you can add additional text and an Icon to the tabs in TabContainer.
" @origin sap.m.sample.TabContainerIcons - https://sdk.openui5.org/entity/sap.m.TabContainer/sample/sap.m.sample.TabContainerIcons (evidence: live 2026-11-15 - part of a collective run; code changed since)
CLASS /z2ui5/cl_smpc_app_451 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_emp,
        name         TYPE string,
        empfirstname TYPE string,
        emplastname  TYPE string,
        position     TYPE string,
        icon         TYPE string,
        modified     TYPE abap_bool,
        salary       TYPE p LENGTH 8 DECIMALS 2,
      END OF ty_s_emp.
    TYPES ty_t_emp TYPE STANDARD TABLE OF ty_s_emp WITH DEFAULT KEY.

    DATA t_employees TYPE ty_t_emp.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.
    " the tab pending the close confirmation (name + row index), kept across
    " the MessageBox round-trip
    DATA close_name  TYPE string.
    DATA close_index TYPE i.

    METHODS view_display.
    METHODS on_event.
    METHODS model_init.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_451 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    me->client = client.
    IF client->check_on_init( ) IS NOT INITIAL.
      model_init( ).
      view_display( ).
    ELSEIF client->check_on_navigated( ) IS NOT INITIAL.
      view_display( ).
    ELSEIF client->check_on_event( ) IS NOT INITIAL.
      on_event( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA temp1 TYPE string_table.
    DATA temp2 TYPE /z2ui5/if_client=>ty_s_event_control.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    CLEAR temp1.
    INSERT `${$parameters>/item}.getName()` INTO TABLE temp1.
    INSERT `${$parameters>/item/oParent}.indexOfItem(${$parameters>/item})` INTO TABLE temp1.
    CLEAR temp2.
    temp2-check_prevent_default = abap_true.
    view->ele( n = `View` ns = `mvc`
        )->a( n = `height`     v = `100%`
        )->a( n = `xmlns:form` v = `sap.ui.layout.form`
        )->a( n = `xmlns:core` v = `sap.ui.core`
        )->a( n = `xmlns:mvc`  v = `sap.ui.core.mvc`
        )->a( n = `xmlns`      v = `sap.m`

        )->ele( `TabContainer`
            )->a( n = `items`             v = client->_bind( t_employees )
            )->a( n = `id`                v = `myTabContainer`
            )->a( n = `showAddNewButton`  v = `true`
            )->a( n = `class`             v = `sapUiResponsiveContentPadding sapUiResponsivePadding--header`
            )->a( n = `addNewButtonPress` v = client->_event( `ADD` )
            " itemCloseHandler calls oEvent.preventDefault() unconditionally and lets a
            " MessageBox.confirm decide - the eBP wire cancels the built-in close and
            " transports the tab name plus its row index (app 093 precedent)
            )->a( n = `itemClose`         v = client->_event( val    = `CLOSE`
                                                              t_arg  = temp1
                                                              s_ctrl = temp2 )

            )->ele( `items`
                )->ele( `TabContainerItem`
                    )->a( n = `name`           v = `{NAME}`
                    )->a( n = `additionalText` v = `{POSITION}`
                    )->a( n = `icon`           v = `{ICON}`
                    )->a( n = `iconTooltip`    v = `iconTooltip`
                    )->a( n = `modified`       v = `{MODIFIED}`

                    )->ele( `content`
                        )->ele( n = `Form` ns = `form`
                            )->a( n = `editable` v = `false`

                            )->ele( n = `title` ns = `form`
                                )->tag( n = `Title` ns = `core`
                                    )->a( n = `text` v = `Employee`

                            )->end(
                            )->ele( n = `layout` ns = `form`
                                )->tag( n = `ResponsiveGridLayout` ns = `form`

                            )->end(
                            )->ele( n = `FormContainer` ns = `form`

                                )->ele( n = `FormElement` ns = `form`
                                    )->a( n = `label` v = `First Name`

                                    )->ele( n = `fields` ns = `form`
                                        )->tag( `Text`
                                            )->a( n = `text` v = `{EMPFIRSTNAME}`

                                    )->end(
                                )->end(

                                )->ele( n = `FormElement` ns = `form`
                                    )->a( n = `label` v = `Last Name`

                                    )->ele( n = `fields` ns = `form`
                                        )->tag( `Text`
                                            )->a( n = `text` v = `{EMPLASTNAME}`

                                    )->end(
                                )->end(

                                )->ele( n = `FormElement` ns = `form`
                                    )->a( n = `label` v = `Position`

                                    )->ele( n = `fields` ns = `form`
                                        )->tag( `Text`
                                            )->a( n = `text` v = `{POSITION}`

                                    )->end(
                                )->end(

                                )->ele( n = `FormElement` ns = `form`
                                    )->a( n = `label` v = `Salary`

                                    )->ele( n = `fields` ns = `form`
                                        )->tag( `Text`
                                            )->a( n = `text` v = `{SALARY} EUR` ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.


  METHOD on_event.
        DATA temp3 TYPE /z2ui5/cl_smpc_app_451=>ty_s_emp.

    CASE client->get_event( ).

      WHEN `ADD`.
        " addNewButtonPressHandler adds a new employee tab
        CLEAR temp3.
        temp3-name = `New employee`.
        temp3-position = `Developer`.
        temp3-icon = `sap-icon://group`.
        temp3-modified = abap_false.
        INSERT temp3 INTO TABLE t_employees.

      WHEN `CLOSE`.
        close_name  = client->get_event_arg( ).
        close_index = client->get_event_arg( 2 ).
        client->message_box_display( text    = |Do you want to close the tab '{ close_name }'?|
                                     type    = `confirm`
                                     onclose = `CLOSE_DECIDE` ).

      WHEN `CLOSE_DECIDE`.
        IF client->get_event_arg( ) = `OK`.
          IF close_index >= 0 AND close_index < lines( t_employees ).
            DELETE t_employees INDEX close_index + 1.
          ENDIF.
          client->message_toast_display( text = |Item closed: { close_name }| duration = `500` ).
        ELSE.
          client->message_toast_display( text = |Item close canceled: { close_name }| duration = `500` ).
        ENDIF.

    ENDCASE.

  ENDMETHOD.


  METHOD model_init.

    " the four employees the controller seeds, verbatim (the first icon is the
    " sample's own image, re-hosted on the demo kit host)
    DATA temp4 TYPE /z2ui5/cl_smpc_app_451=>ty_t_emp.
    DATA temp5 LIKE LINE OF temp4.
    CLEAR temp4.
    CLEAR temp5.
    temp5-name = `Jean Doe`.
    temp5-empfirstname = `Jean`.
    temp5-emplastname = `Doe`.
    temp5-position = `Senior Developer`.
    temp5-icon = `https://sdk.openui5.org/test-resources/sap/m/images/Woman_04.png`.
    temp5-salary = '1455.22'.
    INSERT temp5 INTO TABLE temp4.
    CLEAR temp5.
    temp5-name = `John Smith`.
    temp5-empfirstname = `John`.
    temp5-emplastname = `Smith`.
    temp5-position = `Developer`.
    temp5-icon = `sap-icon://notes`.
    temp5-salary = '1390.77'.
    temp5-modified = abap_true.
    INSERT temp5 INTO TABLE temp4.
    CLEAR temp5.
    temp5-name = `Particia Clark`.
    temp5-empfirstname = `Particia`.
    temp5-emplastname = `Clark`.
    temp5-position = `Developer`.
    temp5-icon = `sap-icon://group`.
    temp5-salary = '1189.00'.
    INSERT temp5 INTO TABLE temp4.
    CLEAR temp5.
    temp5-name = `Tim McAfeed`.
    temp5-empfirstname = `Tim`.
    temp5-emplastname = `McAfeed`.
    temp5-position = `Junior Developer`.
    temp5-icon = `sap-icon://group`.
    temp5-salary = '1235.37'.
    INSERT temp5 INTO TABLE temp4.
    t_employees = temp4.

  ENDMETHOD.

ENDCLASS.
