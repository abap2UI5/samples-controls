" @keywords input sap.m inputvalueupdate simpleform label switch text
" @summary Since 1.24 the value property of sap.m.Input is not updated on every keystroke, but first when the user presses Enter or leaves the input. The change was necessary to fully support the standard UI5 data binding with formatters and types.
" @origin sap.m.sample.InputValueUpdate - https://sdk.openui5.org/entity/sap.m.Input/sample/sap.m.sample.InputValueUpdate (evidence: live 2026-11-15 - part of a collective run)
CLASS /z2ui5/cl_smpc_app_462 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    DATA valueliveupdate TYPE abap_bool.
    DATA inputvalue      TYPE string.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_462 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    me->client = client.
    IF client->check_on_navigated( ) IS NOT INITIAL.
      view_display( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA temp1 TYPE string_table.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    CLEAR temp1.
    INSERT `getValue` INTO TABLE temp1.
    INSERT `setText` INTO TABLE temp1.
    INSERT `${$parameters>/value}` INTO TABLE temp1.
    view->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns:mvc`  v = `sap.ui.core.mvc`
        )->a( n = `xmlns`      v = `sap.m`
        )->a( n = `xmlns:form` v = `sap.ui.layout.form`

        )->ele( n = `SimpleForm` ns = `form`
            )->a( n = `editable` v = `true`
            )->a( n = `layout`   v = `ResponsiveGridLayout`

            )->tag( `Label`
                )->a( n = `text` v = `ValueLiveUpdate`
            )->tag( `Switch`
                )->a( n = `state` v = client->_bind( valueliveupdate )
            )->tag( `Label`
                )->a( n = `text` v = `Type here`
            " onLiveChange writes the value into the Text below - the only leg of the
            " sample that cannot be a binding, since it must show what getValue( )
            " returns even while valueLiveUpdate keeps the model value behind.
            " It needs no round-trip either: setText on the Text by id, with the
            " keystroke value as the argument, is the same write done on the client
            )->tag( `Input`
                )->a( n = `value`           v = client->_bind( inputvalue )
                )->a( n = `valueLiveUpdate` v = client->_bind( valueliveupdate )
                )->a( n = `liveChange`      v = client->follow_up_action( val   = client->cs_event-control_by_id
                                                                          t_arg = temp1 )
            )->tag( `Label`
                )->a( n = `text` v = `oInput.getValue()`
            " no text of its own, exactly as the original: the Text is written
            " by the liveChange wire alone
            )->tag( `Text`
                )->a( n = `id` v = `getValue`
            )->tag( `Label`
                )->a( n = `text` v = `oModel.getProperty()`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( inputvalue ) ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.

ENDCLASS.
